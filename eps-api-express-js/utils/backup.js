// A full backup of the system, as ONE zip file:
//
//   manifest.json          what is inside (date, who, every table and its rows, the photo counts, the database version)
//   README.txt             how to put it back
//   db/<table>.ndjson      every table: a first line with the column names, then one line per row
//   files/storage/...      the evidence photos and documents (the private storage folder)
//   files/uploads/...      the staff profile pictures and the announcement photos
//
// The database is read inside ONE consistent snapshot (so the tables agree with each other even while people keep working), one row
// at a time, and goes into the zip as it is read: a big database never has to fit in memory. The photos are copied as they are (a
// photo is already compressed). The zip is streamed to whoever asked (the browser, or a file on the server).
//
// Left out on purpose: SequelizeMeta (which version of the tables the server has: that belongs to the server), backuplogs (the
// history of backups: a restore must not erase it) and mailjobs (emails waiting to go out).
const fs = require('fs');
const path = require('path');
const { PassThrough } = require('stream');
const archiver = require('archiver');
const mysql2 = require('mysql2');
const { sequelize, BackupLog } = require('../models');
const fileStore = require('./fileStore');
const uploadsDir = require('./uploadsDir');
const config = require('../config/config.js')[process.env.NODE_ENV || 'development'];

const FORMAT = 1;
const SKIP_TABLES = new Set(['sequelizemeta', 'backuplogs', 'mailjobs']);
const BLOBS = new Set(['BLOB', 'TINY_BLOB', 'MEDIUM_BLOB', 'LONG_BLOB']);

const tableOf = (x) => Object.values(x)[0];
exports.SKIP_TABLES = SKIP_TABLES;
exports.FORMAT = FORMAT;

// A connection of its own for the work: exact text for dates and big numbers, bytes for binary columns, the JSON column as text.
exports.connect = () => mysql2.createConnection({
    host: config.host, port: config.port, user: config.username, password: config.password, database: config.database,
    dateStrings: true, supportBigNumbers: true, bigNumberStrings: true, timezone: 'Z', connectTimeout: 60000,
    typeCast: (field, next) => {
        if (field.type === 'JSON') return field.string();
        if (BLOBS.has(field.type) || field.type === 'VAR_STRING' || field.type === 'STRING') {
            if (field.charsetNr === 63) return field.buffer();   // binary
            return field.string();
        }
        return next();
    },
});

// the names of the real tables (not views), minus the ones that stay out of a backup
exports.dataTables = async (p) => {
    const [rows] = await p.query("SHOW FULL TABLES WHERE Table_type = 'BASE TABLE'");
    return rows.map(tableOf).filter((t) => !SKIP_TABLES.has(String(t).toLowerCase())).sort();
};

const encode = (value) => (Buffer.isBuffer(value) ? { $b: value.toString('base64') } : value);

// every file under a folder, as { rel: 'a/b/c.jpg', full: '/…/a/b/c.jpg' } (never a hidden file, never a link)
async function* walk(root, rel = '') {
    let entries;
    try { entries = await fs.promises.readdir(path.join(root, rel), { withFileTypes: true }); } catch (e) { return; }
    for (const entry of entries) {
        if (entry.name.startsWith('.')) continue;
        const next = rel ? `${rel}/${entry.name}` : entry.name;
        if (entry.isDirectory()) yield* walk(root, next);
        else if (entry.isFile()) yield { rel: next, full: path.join(root, rel, entry.name) };
    }
}
exports.walk = walk;

// what is in the two file folders now (for the Maintenance page)
exports.fileStats = async () => {
    const out = { photos: 0, photoBytes: 0, avatars: 0, avatarBytes: 0 };
    for await (const f of walk(fileStore.ROOT)) {
        if (!fileStore.isKey(f.rel)) continue;
        out.photos++; out.photoBytes += (await fs.promises.stat(f.full)).size;
    }
    for await (const f of walk(uploadsDir)) {
        out.avatars++; out.avatarBytes += (await fs.promises.stat(f.full)).size;
    }
    return out;
};

// adds one thing to the zip and waits until the zip has taken it (so thousands of files are never all waiting in memory at once)
const appendAndWait = (archive, source, opts) => new Promise((resolve, reject) => {
    const onEntry = (entry) => { if (entry.name === opts.name) { archive.off('entry', onEntry); archive.off('error', onError); resolve(); } };
    const onError = (error) => { archive.off('entry', onEntry); reject(error); };
    archive.on('entry', onEntry);
    archive.once('error', onError);
    archive.append(source, opts);
});

// Writes the backup to `output` (any writable: the response, or a file). Resolves with what is in it.
//   includeFiles  false = the database only (the safety copy kept before a restore)
//   kind          the name in the history: 'backup', or 'safety' for the copy kept before a restore
//   onProgress    called with { phase, table, tables, rows, files }
exports.createBackup = async ({ output, userId = null, includeFiles = true, kind = 'backup', onProgress = () => {}, aborted = () => false }) => {
    const log = await BackupLog.create({ kind, status: 'running', userId, note: includeFiles ? null : 'database only' });
    const conn = exports.connect();
    const p = conn.promise();
    const archive = archiver('zip', { zlib: { level: 6 } });
    archive.setMaxListeners(0);
    const finished = new Promise((resolve, reject) => {
        output.on('close', resolve);
        output.on('finish', resolve);
        output.on('error', reject);
        archive.on('error', reject);
    });
    archive.pipe(output);

    const manifest = {
        format: FORMAT, app: 'eps', createdAt: new Date().toISOString(), createdBy: userId, includesFiles: includeFiles,
        database: null, migrations: [], tables: {}, files: { storage: 0, uploads: 0, storageBytes: 0, uploadsBytes: 0 },
    };
    let totalRows = 0;

    try {
        await p.query("SET time_zone = '+00:00'");
        await p.query('SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ');
        await p.query('START TRANSACTION WITH CONSISTENT SNAPSHOT');
        const [[v]] = await p.query('SELECT VERSION() AS v');
        manifest.database = v.v;
        const [meta] = await p.query('SELECT name FROM SequelizeMeta ORDER BY name');
        manifest.migrations = meta.map((m) => m.name);

        const tables = await exports.dataTables(p);
        let n = 0;
        for (const table of tables) {
            if (aborted()) throw new Error('The download was cancelled.');
            onProgress({ phase: 'database', table, tables: tables.length, done: n++, rows: totalRows });
            const [cols] = await p.query('SHOW COLUMNS FROM ??', [table]);
            const names = cols.map((c) => c.Field);
            const pass = new PassThrough();
            const done = new Promise((resolve, reject) => {
                const onEntry = (entry) => { if (entry.name === `db/${table}.ndjson`) { archive.off('entry', onEntry); resolve(); } };
                archive.on('entry', onEntry);
                archive.once('error', reject);
            });
            archive.append(pass, { name: `db/${table}.ndjson` });
            const write = (text) => (pass.write(text) ? null : new Promise((r) => pass.once('drain', r)));
            await write(JSON.stringify({ table, columns: names }) + '\n');
            let rows = 0;
            // A FLOAT is shown by MySQL with only 6 digits, which is not the number it stores: asking for it as a DOUBLE gives the
            // exact value, so what is put back is bit for bit the same.
            const select = cols.map((c) => (/^float/i.test(c.Type) ? 'CAST(?? AS DOUBLE)' : '??')).join(', ');
            const stream = conn.query({ sql: `SELECT ${select} FROM ??`, values: [...names, table], rowsAsArray: true }).stream({ highWaterMark: 200 });
            for await (const row of stream) {
                const wait = write(JSON.stringify(row.map(encode)) + '\n');
                if (wait) await wait;
                rows++;
            }
            pass.end();
            await done;
            manifest.tables[table] = { rows, columns: names };
            totalRows += rows;
        }
        await p.query('ROLLBACK'); // the snapshot is only read from

        let files = 0;
        if (includeFiles) {
            onProgress({ phase: 'photos', tables: tables.length, done: tables.length, rows: totalRows, files });
            for await (const f of walk(fileStore.ROOT)) {
                if (aborted()) throw new Error('The download was cancelled.');
                if (!fileStore.isKey(f.rel)) continue;
                const { size } = await fs.promises.stat(f.full);
                await appendAndWait(archive, fs.createReadStream(f.full), { name: `files/storage/${f.rel}`, store: true });
                manifest.files.storage++; manifest.files.storageBytes += size; files++;
                if (files % 50 === 0) onProgress({ phase: 'photos', files, rows: totalRows });
            }
            for await (const f of walk(uploadsDir)) {
                if (aborted()) throw new Error('The download was cancelled.');
                const { size } = await fs.promises.stat(f.full);
                await appendAndWait(archive, fs.createReadStream(f.full), { name: `files/uploads/${f.rel}`, store: true });
                manifest.files.uploads++; manifest.files.uploadsBytes += size; files++;
            }
        }

        manifest.rows = totalRows;
        archive.append(JSON.stringify(manifest, null, 2), { name: 'manifest.json' });
        archive.append(README, { name: 'README.txt' });
        await archive.finalize();
        await finished;
        const sizeBytes = archive.pointer();
        await log.update({
            status: 'ok', sizeBytes, tableCount: Object.keys(manifest.tables).length, rowCount: totalRows,
            fileCount: manifest.files.storage + manifest.files.uploads, finishedAt: new Date(),
        });
        return { sizeBytes, manifest, logId: log.id };
    } catch (error) {
        try { archive.abort(); } catch (e) { /* already closed */ }
        await log.update({ status: 'failed', note: String((error && error.message) || error).slice(0, 500), finishedAt: new Date() }).catch(() => {});
        throw error;
    } finally {
        conn.destroy();
    }
};

const README = `ePS backup
==========

This zip file holds every record of the ePS (eParticipation System) and every photo and document, as they were when it was made
(see manifest.json for the date and the numbers).

It holds personal data of citizens and staff, including the password hashes. Keep it where only the administrators can reach it,
and never email it or put it in a shared folder.

To put it back: sign in to the ePS staff app as a super administrator, open Maintenance, choose "Restore from a backup" and pick
this file. A restore REPLACES all the records with the ones in this file.

db/       one file per table: the first line names the columns, every other line is a row (JSON)
files/    the evidence photos and documents (storage) and the staff profile pictures (uploads)
`;
