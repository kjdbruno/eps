// What may be uploaded. The browser says what a file is (its "mimetype"), so this only keeps out what has no business here: an SVG
// (a picture that can carry a script or fetch other addresses), an executable, an archive. A picture is then always decoded and
// re-encoded by sharp before it is kept, so a file that only claims to be one fails there.
const PICTURES = ['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif'];

const refused = (message) => Object.assign(new Error(message), { status: 400, expose: true });

exports.picturesOnly = (req, file, cb) => {
    if (PICTURES.includes(String(file.mimetype).toLowerCase())) return cb(null, true);
    cb(refused('Only photos (JPG, PNG, WEBP, GIF, HEIC) are allowed.'));
};

exports.picturesOrPdf = (req, file, cb) => {
    const type = String(file.mimetype).toLowerCase();
    if (PICTURES.includes(type) || type === 'application/pdf') return cb(null, true);
    cb(refused('Only photos (JPG, PNG, WEBP, GIF, HEIC) or PDF files are allowed.'));
};

// beside the size of one file: how many parts, and how large the plain fields are, so a form cannot be padded to tie the server up
exports.limits = (fileSize = 5 * 1024 * 1024, files = 5) => ({ fileSize, files, fields: 40, fieldSize: 100 * 1024, parts: files + 40 });
