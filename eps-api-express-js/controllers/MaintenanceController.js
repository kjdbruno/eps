// The Maintenance page: backup, restore, and the numbers that say the system is healthy. Super and admin may back up; only super may restore.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const multer = require('multer');
const { Op } = require('sequelize');
const { sequelize, BackupLog, User } = require('../models');
const backup = require('../utils/backup');
const restore = require('../utils/restore');
const fileStore = require('../utils/fileStore');
const mailQueue = require('../utils/mailQueue');
const maintenance = require('../utils/maintenanceState');
const { logActivity } = require('../utils/activityLog');

const DAY = 86400e3;
const incomingDir = () => path.join(path.dirname(fileStore.ROOT), 'backups', 'incoming');

// ------------------------------------------------------------------ download
// A browser downloads a big file by itself (straight to disk, no memory) but cannot send the sign-in token with a plain link. So the
// page first asks for a ticket (with its token), a random code that works once, for one minute, and then opens the link with it.
const tickets = new Map(); // code -> { userId, role, expires }
const issueTicket = (userId, role) => {
    for (const [code, t] of tickets) if (t.expires < Date.now()) tickets.delete(code);
    const code = crypto.randomBytes(24).toString('hex');
    tickets.set(code, { userId, role, expires: Date.now() + 60e3 });
    return code;
};

let backupsRunning = 0;

exports.ticket = (req, res) => {
    if (restore.busy()) return res.status(409).json({ message: 'A restore is running. Try again when it has finished.' });
    const code = issueTicket(req.userId, req.role);
    res.json({ url: `/api/maintenance/backup/download?ticket=${code}` });
};

exports.download = async (req, res) => {
    const t = tickets.get(String(req.query.ticket || ''));
    tickets.delete(String(req.query.ticket || '')); // once
    if (!t || t.expires < Date.now()) return res.status(403).json({ message: 'This download link has expired. Start the backup again.' });
    if (restore.busy()) return res.status(409).json({ message: 'A restore is running. Try again when it has finished.' });

    const stamp = new Date().toISOString().slice(0, 16).replace('T', '-').replace(':', '');
    res.set({ 'Content-Type': 'application/zip', 'Content-Disposition': `attachment; filename="eps-backup-${stamp}.zip"`, 'Cache-Control': 'no-store', 'X-Accel-Buffering': 'no' });
    let finished = false;
    res.on('close', () => { finished = true; });
    backupsRunning++;
    try {
        const result = await backup.createBackup({ output: res, userId: t.userId, aborted: () => finished && !res.writableEnded });
        logActivity({
            module: 'maintenance', entityId: result.logId, action: 'backup', actorId: t.userId, actorRole: t.role,
            description: `Downloaded a backup (${(result.sizeBytes / 1048576).toFixed(1)} MB, ${result.manifest.rows} records, ${result.manifest.files.storage} photos)`,
        });
    } catch (error) {
        console.error('[backup] failed:', error.message);
        if (!res.headersSent) res.status(500).json({ message: 'The backup could not be made.' });
        else res.destroy();
    } finally {
        backupsRunning--;
    }
};

// ------------------------------------------------------------------ status
let statsCache = { at: 0, value: null };
const fileStats = async () => {
    if (Date.now() - statsCache.at > 60e3) statsCache = { at: Date.now(), value: await backup.fileStats() };
    return statsCache.value;
};

const namesOf = async (ids) => {
    const list = [...new Set(ids.filter(Boolean))];
    if (!list.length) return {};
    const users = await User.findAll({ where: { id: { [Op.in]: list } }, attributes: ['id', 'firstname', 'lastname', 'username'], raw: true });
    return Object.fromEntries(users.map((u) => [u.id, `${u.firstname || ''} ${u.lastname || ''}`.trim() || u.username]));
};

const shape = (row, names) => (row ? {
    id: row.id, kind: row.kind, status: row.status, at: row.finishedAt || row.createdAt, by: names[row.userId] || null,
    sizeBytes: row.sizeBytes === null ? null : Number(row.sizeBytes), tables: row.tableCount, rows: row.rowCount === null ? null : Number(row.rowCount),
    files: row.fileCount, note: row.note,
} : null);

exports.status = async (req, res) => {
    try {
        const [lastBackup, lastRestore] = await Promise.all([
            BackupLog.findOne({ where: { kind: 'backup', status: 'ok' }, order: [['id', 'DESC']], raw: true }),
            BackupLog.findOne({ where: { kind: 'restore', status: 'ok' }, order: [['id', 'DESC']], raw: true }),
        ]);
        const names = await namesOf([lastBackup && lastBackup.userId, lastRestore && lastRestore.userId]);
        const [[db]] = await sequelize.query("SELECT COUNT(*) AS tables, COALESCE(SUM(table_rows), 0) AS approxRows FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE'");
        const at = lastBackup ? new Date(lastBackup.finishedAt || lastBackup.createdAt) : null;
        res.json({
            lastBackup: shape(lastBackup, names),
            lastRestore: shape(lastRestore, names),
            overdue: !at || Date.now() - at.getTime() > DAY,
            database: { tables: Number(db.tables) - backup.SKIP_TABLES.size, approxRows: Number(db.approxRows) },
            files: await fileStats(),
            mail: await mailQueue.stats(),
            restore: restore.progress(),
            backingUp: backupsRunning > 0,
            canRestore: req.role === 'super',
            uptimeSeconds: Math.round(process.uptime()),
        });
    } catch (error) {
        console.error('[maintenance] status:', error);
        res.status(500).json({ message: 'The status could not be read.' });
    }
};

exports.history = async (req, res) => {
    const rows = await BackupLog.findAll({ where: { kind: { [Op.in]: ['backup', 'restore'] } }, order: [['id', 'DESC']], limit: 100, raw: true });
    const names = await namesOf(rows.map((r) => r.userId));
    res.json({ items: rows.map((r) => shape(r, names)) });
};

exports.progress = (req, res) => res.json(restore.progress());

// ------------------------------------------------------------------ restore
// the file waits here, checked, until the person confirms (or an hour passes)
const waiting = new Map(); // id -> { file, userId, at, summary }
const sweep = () => {
    for (const [id, w] of waiting) {
        if (Date.now() - w.at > 3600e3) { fs.promises.unlink(w.file).catch(() => {}); waiting.delete(id); }
    }
};

exports.uploader = multer({
    storage: multer.diskStorage({
        destination: (req, file, cb) => fs.promises.mkdir(incomingDir(), { recursive: true }).then(() => cb(null, incomingDir()), cb),
        filename: (req, file, cb) => cb(null, `${crypto.randomBytes(12).toString('hex')}.zip`),
    }),
    limits: { files: 1, fileSize: parseInt(process.env.RESTORE_MAX_BYTES || String(20 * 1024 ** 3), 10) },
    fileFilter: (req, file, cb) => (/\.zip$/i.test(file.originalname || '') ? cb(null, true)
        : cb(Object.assign(new Error('Choose the .zip file that Download backup gave you.'), { status: 400, expose: true }))),
}).single('file');

exports.restoreUpload = async (req, res) => {
    sweep();
    if (restore.busy()) { if (req.file) fs.promises.unlink(req.file.path).catch(() => {}); return res.status(409).json({ message: 'A restore is already running.' }); }
    if (!req.file) return res.status(400).json({ message: 'Choose the backup file first.' });
    const info = await restore.inspect(req.file.path);
    if (!info.ok) {
        fs.promises.unlink(req.file.path).catch(() => {});
        return res.status(400).json({ message: info.problems[0], problems: info.problems, warnings: info.warnings });
    }
    const id = crypto.randomBytes(12).toString('hex');
    waiting.set(id, { file: req.file.path, userId: req.userId, at: Date.now(), summary: info.summary });
    res.json({ uploadId: id, summary: info.summary, warnings: info.warnings });
};

exports.restoreStart = async (req, res) => {
    const { uploadId, confirm } = req.body || {};
    const mode = String((req.body || {}).mode || 'replace');
    if (mode !== 'replace' && mode !== 'add') return res.status(400).json({ message: 'Choose how to restore: overwrite or add.' });
    const w = waiting.get(String(uploadId || ''));
    if (!w || w.userId !== req.userId) return res.status(404).json({ message: 'That backup file is no longer waiting. Choose it again.' });
    if (String(confirm || '').trim() !== 'RESTORE') return res.status(400).json({ message: 'Type RESTORE to confirm.' });
    waiting.delete(String(uploadId));
    try {
        await restore.start({ file: w.file, userId: req.userId, mode });
    } catch (error) {
        fs.promises.unlink(w.file).catch(() => {});
        return res.status(error.status || 500).json({ message: error.expose ? error.message : 'The restore could not start.' });
    }
    logActivity({
        module: 'maintenance', entityId: null, action: 'restore', actorId: req.userId, actorRole: req.role,
        description: mode === 'add' ? `Started adding what is missing from a backup made ${w.summary.createdAt}` : `Started restoring (overwrite) a backup made ${w.summary.createdAt}`,
    });
    res.status(202).json({ message: 'The restore has started.' });
};

exports.restoreDiscard = (req, res) => {
    const w = waiting.get(req.params.id);
    if (w && w.userId === req.userId) { fs.promises.unlink(w.file).catch(() => {}); waiting.delete(req.params.id); }
    res.json({ message: 'Discarded.' });
};

exports.isRestoring = maintenance.isActive;
