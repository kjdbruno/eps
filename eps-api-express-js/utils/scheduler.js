// The few things the server does by itself, on a timer (there is no other scheduler on the machine):
//
//   * the daily backup reminder: every morning, when nobody has made a backup in the last 24 hours, every super admin and admin
//     gets a notification (the bell in the staff app, and an email to ALERT_EMAIL when that is set). At most one a day, and none
//     when a backup was made in the last 24 hours.
//   * clearing out old rows of the mail outbox, and old restore uploads.
//
// One server runs these. If the API ever ran as several copies, a reminder could go out once per copy: the check "was one sent
// today?" reads the database first, so the second copy would normally see the first one's row and stay quiet.
const fs = require('fs');
const path = require('path');
const moment = require('moment');
const { Op } = require('sequelize');
const { BackupLog, User, Notification } = require('../models');
const mailQueue = require('./mailQueue');
const mailFrom = require('./mailFrom');
const fileStore = require('./fileStore');
const { getIo } = require('./realtime');
const { pushNotifications } = require('./notifySocket');

const DAY = 86400e3;
const REMINDER_HOUR = Math.min(23, Math.max(0, parseInt(process.env.BACKUP_REMINDER_HOUR || '8', 10)));
const CHECK_MS = 10 * 60e3;

const alertEmails = () => String(process.env.ALERT_EMAIL || '').split(',').map((s) => s.trim()).filter(Boolean);

const backupReminder = async () => {
    const now = new Date();
    if (now.getHours() < REMINDER_HOUR) return;                                         // not before the morning
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    if (await BackupLog.findOne({ where: { kind: 'reminder', createdAt: { [Op.gte]: startOfToday } } })) return; // already today

    const last = await BackupLog.findOne({ where: { kind: 'backup', status: 'ok' }, order: [['id', 'DESC']], raw: true });
    const lastAt = last ? new Date(last.finishedAt || last.createdAt) : null;
    if (lastAt && now - lastAt < DAY) return;                                           // backed up in the last 24 hours

    const days = lastAt ? Math.floor((now - lastAt) / DAY) : null;
    const content = lastAt
        ? `Backup reminder: the last backup was made ${moment(lastAt).format('MMM D, YYYY [at] h:mm A')}${days >= 1 ? ` (${days} day${days === 1 ? '' : 's'} ago)` : ''}. Open Maintenance and download a new one.`
        : 'Backup reminder: no backup has been made yet. Open Maintenance and download one.';

    const admins = await User.findAll({ where: { role: { [Op.in]: ['super', 'admin'] }, isActive: true }, attributes: ['id'], raw: true });
    for (const a of admins) {
        await Notification.create({ receiverId: a.id, content });
        try { const io = getIo(); if (io) await pushNotifications(io, a.id); } catch (e) { /* the bell shows it at the next sign-in */ }
    }
    for (const to of alertEmails()) {
        await mailQueue.enqueue({ from: mailFrom(), to, subject: 'ePS: time to back up the system', text: `${content}\n\nSign in to the ePS staff app, open Maintenance, and choose Download backup.`, kind: 'backup-reminder' });
    }
    await BackupLog.create({ kind: 'reminder', status: 'ok', note: `sent to ${admins.length} people`, finishedAt: now });
    console.log(`[maintenance] backup reminder sent to ${admins.length} people`);
};

// restore uploads that were never confirmed, and the oldest finished downloads' leftovers, are removed after a day
const clearIncoming = async () => {
    const dir = path.join(path.dirname(fileStore.ROOT), 'backups', 'incoming');
    let names = [];
    try { names = await fs.promises.readdir(dir); } catch (e) { return; }
    for (const n of names) {
        const f = path.join(dir, n);
        try { if (Date.now() - (await fs.promises.stat(f)).mtimeMs > DAY) await fs.promises.unlink(f); } catch (e) { /* gone already */ }
    }
};

let lastHousekeeping = 0;
const tick = async () => {
    try { await backupReminder(); } catch (error) { console.error('[maintenance] reminder:', error.message); }
    if (Date.now() - lastHousekeeping > DAY) {
        lastHousekeeping = Date.now();
        try { await mailQueue.cleanup(); await clearIncoming(); } catch (error) { console.error('[maintenance] housekeeping:', error.message); }
    }
};

let timer = null;
exports.start = () => {
    if (timer) return;
    timer = setInterval(tick, CHECK_MS);
    timer.unref();
    setTimeout(tick, 2 * 60e3).unref(); // a first look two minutes after the server starts
};
exports._backupReminder = backupReminder;
