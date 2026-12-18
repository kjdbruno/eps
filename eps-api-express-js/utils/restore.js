// Putting a backup (utils/backup.js) back.
//
//   inspect(file)        opens the zip, checks it is an ePS backup this server can take, and says what is in it. Changes nothing.
//   start({...})         puts the zip back. Runs in the background; progress() says how far. Two ways (mode):
//                          'replace'  every record is replaced with the ones in the zip, and its photos are written over the ones here;
//                          'add'      nothing here is changed or removed: only the records and photos that are not here yet are added.
//                                     A record counts as "here" when a record with the same id (or the same unique value) exists.
//
// How it stays safe:
//   * a copy of the database as it is NOW is saved on the server first (the last three are kept), so a wrong file can be undone;
//   * the records are changed inside ONE database transaction: if anything goes wrong it is rolled back, and the
//     data is exactly as it was before. Nothing half-restored is ever left. (In 'add' mode the transaction is also rolled back when an
//     added record would point at a record that is not here, so the data never ends up with broken links);
//   * while it runs every other request is answered "being restored" (utils/maintenanceState.js);
//   * the photos are only written after the records are in. A photo the backup does not have is left where it is (never deleted);
//     in 'add' mode a photo that is already here is left alone too;
//   * a file name inside the zip is only accepted when it is a name this system would have made itself, so a crafted zip cannot
//     write anywhere else on the server.
const fs = require('fs');
const path = require('path');
const readline = require('readline');
const yauzl = require('yauzl');
const { sequelize, BackupLog } = require('../models');
const backup = require('./backup');
const fileStore = require('./fileStore');
const uploadsDir = require('./uploadsDir');
const maintenance = require('./maintenanceState');
const authCache = require('./authCache');
const { emitChanged } = require('./realtime');

const openZip = (file) => new Promise((resolve, reject) => yauzl.open(file, { lazyEntries: true, autoClose: false }, (e, z) => (e ? reject(e) : resolve(z))));
const readEntries = (zip) => new Promise((resolve, reject) => {
    const map = new Map();
    zip.on('entry', (entry) => { map.set(entry.fileName, entry); zip.readEntry(); });
    zip.once('end', () => resolve(map));
    zip.once('error', reject);
    zip.readEntry();
});
const streamOf = (zip, entry) => new Promise((resolve, reject) => zip.openReadStream(entry, (e, s) => (e ? reject(e) : resolve(s))));
const textOf = async (zip, entry) => {
    const chunks = [];
    for await (const c of await streamOf(zip, entry)) chunks.push(c);
    return Buffer.concat(chunks).toString('utf8');
};

const SAFE_UPLOAD = /^[A-Za-z0-9][A-Za-z0-9._-]{0,120}$/;

let state = idle();
function idle() {
    return { running: false, phase: 'idle', message: '', tablesTotal: 0, tablesDone: 0, rowsTotal: 0, rowsDone: 0, filesTotal: 0, filesDone: 0, mode: 'replace', rowsAdded: 0, rowsKept: 0, filesAdded: 0, filesKept: 0, startedAt: null, finishedAt: null, ok: null, error: null, safetyCopy: null };
}
exports.progress = () => ({ ...state });
exports.busy = () => state.running;

// What is in this file, and can this server take it? { ok, problems[], warnings[], summary }
exports.inspect = async (file) => {
    const problems = [];
    const warnings = [];
    let zip;
    try {
        zip = await openZip(file);
        const entries = await readEntries(zip);
        const m = entries.get('manifest.json');
        if (!m) return { ok: false, problems: ['This is not an ePS backup: it has no manifest.'], warnings, summary: null };
        const manifest = JSON.parse(await textOf(zip, m));
        if (manifest.app !== 'eps' || manifest.format !== backup.FORMAT) {
            return { ok: false, problems: ['This is not an ePS backup this version of the system can read.'], warnings, summary: null };
        }
        const [rows] = await sequelize.query('SELECT name FROM SequelizeMeta');
        const have = new Set(rows.map((r) => r.name));
        const theirs = new Set(manifest.migrations || []);
        const newer = [...theirs].filter((n) => !have.has(n));
        if (newer.length) problems.push(`This backup was made by a newer version of the system (${newer.length} database change${newer.length === 1 ? '' : 's'} this server does not have). Update the system first.`);
        const older = [...have].filter((n) => !theirs.has(n));
        if (older.length) warnings.push(`This backup was made by an older version of the system: ${older.length} newer database change${older.length === 1 ? '' : 's'} will start empty.`);

        const conn = backup.connect();
        let current;
        try { current = await backup.dataTables(conn.promise()); } finally { conn.destroy(); }
        const names = Object.keys(manifest.tables || {});
        const unknown = names.filter((t) => !current.includes(t));
        if (unknown.length) warnings.push(`${unknown.length} table${unknown.length === 1 ? '' : 's'} in the backup (${unknown.slice(0, 3).join(', ')}) do not exist here and will be skipped.`);
        const missing = names.filter((t) => !entries.has(`db/${t}.ndjson`));
        if (missing.length) problems.push(`The file is damaged: the data of ${missing.slice(0, 3).join(', ')} is missing.`);
        if (!manifest.includesFiles) warnings.push('This backup has no photos: the photos on the server stay as they are.');

        return {
            ok: problems.length === 0, problems, warnings,
            summary: {
                createdAt: manifest.createdAt, createdBy: manifest.createdBy, tables: names.length, rows: manifest.rows || 0,
                photos: manifest.files ? manifest.files.storage : 0, avatars: manifest.files ? manifest.files.uploads : 0,
                fileBytes: manifest.files ? manifest.files.storageBytes + manifest.files.uploadsBytes : 0, includesFiles: !!manifest.includesFiles,
            },
        };
    } catch (error) {
        return { ok: false, problems: ['That file could not be read as a backup. Is it the zip file the system gave you?'], warnings, summary: null };
    } finally {
        if (zip) zip.close();
    }
};

const SAFETY_KEEP = 3;
const safetyDir = () => path.join(path.dirname(fileStore.ROOT), 'backups');

const saveSafetyCopy = async (userId) => {
    const dir = safetyDir();
    await fs.promises.mkdir(dir, { recursive: true });
    const stamp = new Date().toISOString().replace(/[:.]/g, '-');
    const file = path.join(dir, `before-restore-${stamp}.zip`);
    const output = fs.createWriteStream(file, { mode: 0o640 });
    await backup.createBackup({ output, userId, includeFiles: false, kind: 'safety' });
    const old = (await fs.promises.readdir(dir)).filter((f) => /^before-restore-.*\.zip$/.test(f)).sort().reverse().slice(SAFETY_KEEP);
    for (const f of old) await fs.promises.unlink(path.join(dir, f)).catch(() => {});
    return file;
};

const decode = (value) => (value && typeof value === 'object' && typeof value.$b === 'string' ? Buffer.from(value.$b, 'base64') : value);

// the records, all in one transaction. replace: empty every table first. add: leave what is there, insert what is not (INSERT IGNORE)
const restoreDatabase = async (zip, entries, manifest, mode) => {
    const conn = backup.connect();
    const p = conn.promise();
    try {
        await p.query("SET time_zone = '+00:00'");
        await p.query('SET FOREIGN_KEY_CHECKS = 0');
        await p.beginTransaction();
        try {
            const current = await backup.dataTables(p);
            if (mode === 'replace') for (const table of current) await p.query('DELETE FROM ??', [table]);

            const tables = Object.keys(manifest.tables).filter((t) => current.includes(t));
            state.tablesTotal = tables.length;
            state.rowsTotal = tables.reduce((sum, t) => sum + (manifest.tables[t].rows || 0), 0);
            for (const table of tables) {
                state.message = table;
                const [cols] = await p.query('SHOW COLUMNS FROM ??', [table]);
                const have = new Set(cols.map((c) => c.Field));
                const entry = entries.get(`db/${table}.ndjson`);
                const lines = readline.createInterface({ input: await streamOf(zip, entry), crlfDelay: Infinity });
                let names = null; let keep = []; let columns = []; let batch = []; let size = 0;
                const flush = async () => {
                    if (!batch.length) return;
                    const [result] = await p.query(`INSERT ${mode === 'add' ? 'IGNORE ' : ''}INTO ?? (??) VALUES ?`, [table, columns, batch]);
                    const added = mode === 'add' ? result.affectedRows : batch.length;
                    state.rowsAdded += added; state.rowsKept += batch.length - added;
                    state.rowsDone += batch.length;
                    batch = []; size = 0;
                };
                for await (const line of lines) {
                    if (!line) continue;
                    const data = JSON.parse(line);
                    if (!names) {
                        names = data.columns;
                        keep = names.map((n, i) => (have.has(n) ? i : -1)).filter((i) => i >= 0);
                        columns = keep.map((i) => names[i]);
                        continue;
                    }
                    batch.push(keep.map((i) => decode(data[i])));
                    size += line.length;
                    if (batch.length >= 500 || size > 2e6) await flush();
                }
                await flush();
                state.tablesDone++;
            }
            if (mode === 'add') await assertNoBrokenLinks(p);
            await p.query('SET FOREIGN_KEY_CHECKS = 1');
            await p.commit();
        } catch (error) {
            await p.rollback().catch(() => {});
            throw error;
        }
    } finally {
        conn.destroy();
    }
};

// 'add' mode runs with the foreign-key checks off (the backup's records arrive in any order), so afterwards make sure every link
// still lands on a record. If not, the backup does not fit with what is here: the caller rolls everything back.
const assertNoBrokenLinks = async (p) => {
    const [fks] = await p.query(`SELECT TABLE_NAME AS child, COLUMN_NAME AS col, REFERENCED_TABLE_NAME AS parent, REFERENCED_COLUMN_NAME AS pcol
        FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA = DATABASE() AND REFERENCED_TABLE_NAME IS NOT NULL`);
    let broken = 0;
    for (const fk of fks) {
        const [[row]] = await p.query('SELECT COUNT(*) AS n FROM ?? c LEFT JOIN ?? p ON c.?? = p.?? WHERE c.?? IS NOT NULL AND p.?? IS NULL', [fk.child, fk.parent, fk.col, fk.pcol, fk.col, fk.pcol]);
        broken += Number(row.n);
    }
    if (broken) {
        throw Object.assign(new Error(`${broken} of the records to add belong to records that are not here, so the backup does not fit with the records in the system.`), { fit: true });
    }
};

const writeFileSafely = async (stream, dest) => {
    await fs.promises.mkdir(path.dirname(dest), { recursive: true });
    const part = `${dest}.part`;
    await new Promise((resolve, reject) => {
        const out = fs.createWriteStream(part, { mode: 0o640 });
        stream.on('error', reject);
        out.on('error', reject);
        out.on('finish', resolve);
        stream.pipe(out);
    });
    await fs.promises.rename(part, dest);
};

// the photos: only names this system would have made, only inside its own two folders
const restoreFiles = async (zip, entries, mode) => {
    const jobs = [];
    for (const name of entries.keys()) {
        if (name.startsWith('files/storage/')) {
            const key = name.slice('files/storage/'.length);
            const dest = fileStore.absolutePath(key);
            if (dest) jobs.push({ name, dest });
        } else if (name.startsWith('files/uploads/')) {
            const rel = name.slice('files/uploads/'.length);
            if (rel.split('/').every((part) => SAFE_UPLOAD.test(part))) {
                const dest = path.join(uploadsDir, ...rel.split('/'));
                if (dest.startsWith(uploadsDir + path.sep)) jobs.push({ name, dest });
            }
        }
    }
    state.filesTotal = jobs.length;
    for (const job of jobs) {
        if (mode === 'add' && await fs.promises.access(job.dest).then(() => true, () => false)) {
            state.filesKept++;
        } else {
            await writeFileSafely(await streamOf(zip, entries.get(job.name)), job.dest);
            state.filesAdded++;
        }
        state.filesDone++;
    }
    return jobs.length;
};

// Starts the restore in the background. The caller has already run inspect() and shown the result to the person.
exports.start = async ({ file, userId, mode = 'replace' }) => {
    if (mode !== 'replace' && mode !== 'add') throw Object.assign(new Error('Choose how to restore: overwrite or add.'), { status: 400, expose: true });
    if (state.running) throw Object.assign(new Error('A restore is already running.'), { status: 409, expose: true });
    state = { ...idle(), running: true, mode, phase: 'checking', message: 'Checking the file', startedAt: new Date() };
    const log = await BackupLog.create({ kind: 'restore', status: 'running', userId });
    maintenance.begin();

    (async () => {
        let zip;
        try {
            zip = await openZip(file);
            const entries = await readEntries(zip);
            const manifest = JSON.parse(await textOf(zip, entries.get('manifest.json')));

            state.phase = 'safety'; state.message = 'Saving a copy of the data as it is now';
            state.safetyCopy = path.basename(await saveSafetyCopy(userId));

            state.phase = 'database'; state.message = mode === 'add' ? 'Adding the records that are missing' : 'Putting the records back';
            await restoreDatabase(zip, entries, manifest, mode);
            authCache.clear();

            state.phase = 'files'; state.message = mode === 'add' ? 'Adding the photos that are missing' : 'Putting the photos back';
            const files = await restoreFiles(zip, entries, mode);

            state.phase = 'done'; state.ok = true;
            state.message = mode === 'add' ? 'Done. What was missing has been added; nothing that was here was changed.' : 'The backup is restored.';
            await log.update({
                status: 'ok', tableCount: state.tablesDone, rowCount: state.rowsDone, fileCount: files, finishedAt: new Date(),
                note: mode === 'add'
                    ? `added what was missing from the backup made ${manifest.createdAt}: ${state.rowsAdded} records and ${state.filesAdded} photos added, ${state.rowsKept} records and ${state.filesKept} photos were already here; a copy of the earlier data is ${state.safetyCopy}`
                    : `restored the backup made ${manifest.createdAt}; a copy of the earlier data is ${state.safetyCopy}`,
            });
        } catch (error) {
            console.error('[restore] failed:', error);
            // the records are only changed once the whole database part has worked (one transaction)
            const recordsDone = state.phase === 'files';
            state.phase = 'failed'; state.ok = false;
            state.error = String((error && error.message) || error).slice(0, 300);
            state.message = error && error.fit
                ? 'Nothing was changed: the backup does not fit with the records here. Use overwrite instead, or choose a backup made from this system.'
                : recordsDone
                ? 'The records are restored, but some photos could not be put back. Restore the same file again to retry them.'
                : 'The restore failed. The records were not changed.';
            await log.update({ status: 'failed', note: state.error, finishedAt: new Date() }).catch(() => {});
        } finally {
            if (zip) zip.close();
            state.running = false; state.finishedAt = new Date();
            maintenance.end();
            fs.promises.unlink(file).catch(() => {});
            emitChanged('maintenance', 'restored');
        }
    })();
};
