// Where the evidence photos and documents are kept: files in a PRIVATE folder, not text inside the database.
//
//   Folder     STORAGE_DIR in .env, otherwise "storage" beside where the server runs. It is never served as a web folder
//              (unlike public/uploads, which holds the staff profile pictures): the only way to a file is the signed link below.
//   Names      a random 32-character name in complaints/2026/12/ or responses/2026/12/, never the name the visitor gave the file,
//              so a name cannot be guessed and nothing a visitor typed ever becomes part of a path.
//   Database   the row keeps only that short key (the original file name is kept for display). A key is checked against a strict
//              pattern before it is ever turned into a path, so a bad value can never point outside the folder.
//   Showing    the API hands the screens a link that is valid for a few hours and signed with the server's secret
//              (/api/file/c/12?u=5&e=...&s=...). A link made for one person on one file cannot be turned into another file, and it
//              stops working by itself. Links are only created inside the requests that already check who may see the feedback.
//   Uploads    a picture is decoded and re-encoded (so a file that only claims to be a picture fails, and the camera's location and
//              other hidden data are dropped), an SVG is refused, and a huge picture that would use all the memory is refused. A PDF
//              must really start like one.
//
// Old rows that still hold a "data:...;base64," picture keep working as they are: utils/legacyFileMigration.js moves them to files.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const sharp = require('sharp');

// (written as a plain relative name, which path.resolve reads from where the server runs; the bundler must not take this folder for a file to pack)
const ROOT = path.resolve(process.env.STORAGE_DIR || 'storage');
const KEY_PATTERN = /^(complaints|responses)\/\d{4}\/\d{2}\/[a-f0-9]{32}\.(jpg|png|pdf)$/;
const TYPES = { jpg: 'image/jpeg', png: 'image/png', pdf: 'application/pdf' };
const PICTURE_FORMATS = ['jpeg', 'png', 'webp', 'gif', 'heif', 'avif'];
const MAX_SIDE = 1280;                    // longest side of a kept picture
const MAX_PIXELS = 40 * 1000 * 1000;      // a decompression bomb (a tiny file that opens into gigabytes) is refused

const badUpload = (message) => Object.assign(new Error(message), { status: 400, expose: true });

exports.ROOT = ROOT;
exports.isKey = (value) => typeof value === 'string' && KEY_PATTERN.test(value);
exports.typeOf = (key) => TYPES[String(key).split('.').pop()] || 'application/octet-stream';

// the full path of a key, or null when it is not a key we made
const absolutePath = (key) => {
    if (!exports.isKey(key)) return null;
    const full = path.join(ROOT, ...key.split('/'));
    return full.startsWith(ROOT + path.sep) ? full : null;
};
exports.absolutePath = absolutePath;

const put = async (folder, buffer, ext) => {
    const now = new Date();
    const key = `${folder}/${now.getUTCFullYear()}/${String(now.getUTCMonth() + 1).padStart(2, '0')}/${crypto.randomBytes(16).toString('hex')}.${ext}`;
    const full = absolutePath(key);
    await fs.promises.mkdir(path.dirname(full), { recursive: true });
    await fs.promises.writeFile(full, buffer, { flag: 'wx', mode: 0o640 }); // wx: never overwrite a file that exists
    return key;
};

// Is this really a photo (not an SVG, not a renamed program)? Throws a 400 error when it is not. Used before anything is saved.
exports.checkPicture = async (buffer) => {
    let meta;
    try { meta = await sharp(buffer, { limitInputPixels: MAX_PIXELS }).metadata(); } catch (e) { throw badUpload('That file is not a photo this system can read.'); }
    if (!PICTURE_FORMATS.includes(meta.format)) throw badUpload('Only photos (JPG, PNG, WEBP, GIF, HEIC) are allowed.');
    return meta;
};

// a photo from an upload (or from the old database): decoded, turned upright, made smaller, saved without its hidden data
exports.saveImage = async (folder, buffer) => {
    const meta = await exports.checkPicture(buffer);
    const isPng = meta.format === 'png';
    let pipeline = sharp(buffer, { limitInputPixels: MAX_PIXELS }).rotate().resize({ width: MAX_SIDE, height: MAX_SIDE, fit: 'inside', withoutEnlargement: true });
    pipeline = isPng ? pipeline.png({ compressionLevel: 9 }) : pipeline.flatten({ background: '#ffffff' }).jpeg({ quality: 82, mozjpeg: true });
    let out;
    try { out = await pipeline.toBuffer(); } catch (e) { throw badUpload('That photo could not be read.'); }
    return put(folder, out, isPng ? 'png' : 'jpg');
};

// a PDF is kept as it is, but only when it really is one
exports.checkPdf = (buffer) => {
    if (!buffer || buffer.length < 8 || buffer.subarray(0, 5).toString('latin1') !== '%PDF-') throw badUpload('That file is not a PDF.');
};
exports.savePdf = async (folder, buffer) => {
    exports.checkPdf(buffer);
    return put(folder, buffer, 'pdf');
};

// A file that was already checked and resized when it was first saved inline (the old way): kept byte for byte when it is a JPEG or a
// PNG, so moving it out of the database does not compress it a second time. Anything else goes through the normal checks.
exports.saveExisting = async (folder, buffer, mime) => {
    if (mime === 'application/pdf') return exports.savePdf(folder, buffer);
    const meta = await exports.checkPicture(buffer);
    if (meta.format === 'jpeg') return put(folder, buffer, 'jpg');
    if (meta.format === 'png') return put(folder, buffer, 'png');
    return exports.saveImage(folder, buffer);
};

// forget files (best effort: a file that is already gone is not an error)
exports.remove = async (values) => {
    for (const value of [].concat(values || [])) {
        const full = absolutePath(value);
        if (full) await fs.promises.unlink(full).catch(() => {});
    }
};

// a stored picture (a key, or an old data: picture) as { mediaType, data(base64) } for the AI that reads the photos
exports.readForVision = async (value) => {
    const legacy = /^data:([^;]+);base64,(.+)$/.exec(value || '');
    if (legacy) return { mediaType: legacy[1], data: legacy[2] };
    const full = absolutePath(value);
    if (!full) return null;
    try { return { mediaType: exports.typeOf(value), data: (await fs.promises.readFile(full)).toString('base64') }; } catch (e) { return null; }
};

// ---- signed links ------------------------------------------------------------------------------------------------------------------
const LINK_HOURS = parseInt(process.env.FILE_LINK_HOURS || '4', 10);
const sign = (kind, id, userId, expires) =>
    crypto.createHmac('sha256', String(process.env.JWT_SECRET || '')).update(`file-link|${kind}|${id}|${userId}|${expires}`).digest('hex').slice(0, 40);

const baseUrl = (req) => (process.env.PUBLIC_API_URL ? process.env.PUBLIC_API_URL.replace(/\/+$/, '') : `${req.protocol}://${req.get('host')}`);

// A link that ends on a whole hour, so the same file has the same link for the whole hour (the browser keeps the picture instead of
// downloading it again every time the page is opened).
const link = (req, kind, id, userId) => {
    const expires = (Math.floor(Date.now() / 3600000) + 1 + LINK_HOURS) * 3600;
    return `${baseUrl(req)}/api/file/${kind}/${id}?u=${userId || 0}&e=${expires}&s=${sign(kind, id, userId || 0, expires)}`;
};

exports.linkIsValid = (kind, id, userId, expires, signature) => {
    if (!['c', 'r'].includes(kind) || !(id > 0) || !(expires * 1000 > Date.now())) return false;
    const a = Buffer.from(String(signature || ''));
    const b = Buffer.from(sign(kind, id, userId, expires));
    return a.length === b.length && crypto.timingSafeEqual(a, b);
};

const swap = (kind, file, req, userId) => {
    if (file && exports.isKey(file.file)) file.file = link(req, kind, file.id, userId);
};

// Turns the stored keys of a feedback (as plain JSON) into links, in place: its own files and the files of its responses.
// userId is who is looking (0 for the public tracking page, which is proven by reference number + access code instead).
exports.presentComplaint = (complaint, req, userId) => {
    if (!complaint) return complaint;
    (complaint.complaintFiles || []).forEach((f) => swap('c', f, req, userId));
    (complaint.responses || []).forEach((r) => (r.responseFiles || []).forEach((f) => swap('r', f, req, userId)));
    return complaint;
};

exports.presentResponses = (responses, req, userId) => {
    (responses || []).forEach((r) => (r.responseFiles || []).forEach((f) => swap('r', f, req, userId)));
    return responses;
};
