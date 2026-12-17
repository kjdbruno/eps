'use strict';
// Serves one built web app (a folder of static files) with "history" routing: any path that is not a file answers with index.html.
//   node serve.js <folder> <port>
// No dependencies: it is all that runs on the server for the three web apps (the build files are the only thing there).
const http = require('http');
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const root = path.resolve(process.argv[2] || '.');
const port = parseInt(process.argv[3] || '8080', 10);
const TYPES = {
    '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png',
    '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.webp': 'image/webp', '.ico': 'image/x-icon',
    '.woff': 'font/woff', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.map': 'application/json', '.txt': 'text/plain; charset=utf-8',
    '.webmanifest': 'application/manifest+json',
};

// What every answer carries. The apps are plain static files, so what protects the people using them is the browser being told what
// a page may and may not do:
//   script-src 'self'        only the app's own scripts run: a script injected into a page (typed text, a link) is not run
//   frame-ancestors 'none'   no other site can put the app in a frame (click-jacking)
//   object-src / base-uri    no plug-ins, and the page's <base> cannot be redirected
//   the rest is as open as the apps need: pictures, maps and the API on its own port.
const SECURITY = {
    'X-Content-Type-Options': 'nosniff',
    'X-Frame-Options': 'DENY',
    'Referrer-Policy': 'strict-origin-when-cross-origin',
    'Permissions-Policy': 'geolocation=(self), camera=(self), microphone=(), payment=(), usb=()',
    'Cross-Origin-Opener-Policy': 'same-origin',
    'Content-Security-Policy': [
        "default-src 'self'",
        "script-src 'self'",
        "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
        "font-src 'self' data: https://fonts.gstatic.com",
        "img-src 'self' data: blob: http: https:",
        "media-src 'self' data: blob: http: https:",
        "connect-src 'self' http: https: ws: wss:",
        "frame-src 'self' blob: data: http: https:",
        "worker-src 'self' blob:",
        "object-src 'none'",
        "base-uri 'self'",
        "form-action 'self'",
        "frame-ancestors 'none'",
    ].join('; '),
};

// The citizen portal (the folder served is called "external") has "Continue with Google": its button is a script, a style sheet and a frame
// from accounts.google.com, and its pop-up has to be able to talk back to the page (COOP same-origin-allow-popups). Nothing else gets that:
// the staff app and the kiosk keep the strict policy.
if (path.basename(root) === 'external') {
    SECURITY['Content-Security-Policy'] = SECURITY['Content-Security-Policy']
        .replace("script-src 'self'", "script-src 'self' https://accounts.google.com/gsi/client")
        .replace("style-src 'self'", "style-src 'self' https://accounts.google.com/gsi/style");
    SECURITY['Cross-Origin-Opener-Policy'] = 'same-origin-allow-popups';
}

// text is sent compressed (a built app is several MB of JavaScript: brotli makes it a quarter of that). Each file is compressed once,
// the first time somebody asks for it, and the result is kept in memory until the file changes.
const COMPRESSIBLE = new Set(['.html', '.js', '.mjs', '.css', '.json', '.svg', '.map', '.txt', '.webmanifest', '.ico']);
const packed = new Map(); // "file|encoding" -> { mtime, body }
const pack = (file, stat, encoding) => new Promise((resolve, reject) => {
    const key = `${file}|${encoding}`;
    const hit = packed.get(key);
    if (hit && hit.mtime === stat.mtimeMs) return resolve(hit.body);
    fs.readFile(file, (err, raw) => {
        if (err) return reject(err);
        const done = (e, body) => {
            if (e) return reject(e);
            packed.set(key, { mtime: stat.mtimeMs, body });
            resolve(body);
        };
        if (encoding === 'br') zlib.brotliCompress(raw, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: raw.length } }, done);
        else zlib.gzip(raw, { level: 9 }, done);
    });
});

const send = (req, res, file, stat, status = 200) => {
    const ext = path.extname(file).toLowerCase();
    const headers = { ...SECURITY, 'Content-Type': TYPES[ext] || 'application/octet-stream', Vary: 'Accept-Encoding' };
    // built file names carry a hash: keep them for good; index.html must always be checked again (it names the current hashed files)
    headers['Cache-Control'] = ext === '.html' ? 'no-cache' : (/[\\/]assets[\\/]/.test(file) ? 'public, max-age=31536000, immutable' : 'public, max-age=3600');
    headers.ETag = `W/"${stat.size.toString(16)}-${Math.floor(stat.mtimeMs).toString(16)}"`;
    headers['Last-Modified'] = stat.mtime.toUTCString();
    if (status === 200 && req.headers['if-none-match'] === headers.ETag) { res.writeHead(304, headers); return res.end(); }

    const accepts = String(req.headers['accept-encoding'] || '');
    const encoding = COMPRESSIBLE.has(ext) && stat.size > 1024 ? (/\bbr\b/.test(accepts) ? 'br' : (/\bgzip\b/.test(accepts) ? 'gzip' : '')) : '';
    if (encoding) {
        return pack(file, stat, encoding).then((body) => {
            res.writeHead(status, { ...headers, 'Content-Encoding': encoding, 'Content-Length': body.length });
            res.end(req.method === 'HEAD' ? undefined : body);
        }).catch(() => { res.writeHead(500); res.end(); });
    }
    res.writeHead(status, { ...headers, 'Content-Length': stat.size });
    if (req.method === 'HEAD') return res.end();
    fs.createReadStream(file).on('error', () => res.end()).pipe(res);
};

http.createServer((req, res) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') { res.writeHead(405, { Allow: 'GET, HEAD', ...SECURITY }); return res.end(); }
    let rel;
    try { rel = decodeURIComponent(new URL(req.url, 'http://x').pathname); } catch { res.writeHead(400); return res.end(); }
    const file = path.join(root, path.normalize(rel));
    if (file !== root && !file.startsWith(root + path.sep)) { res.writeHead(403); return res.end(); }
    fs.stat(file, (err, stat) => {
        if (!err && stat.isFile()) return send(req, res, file, stat);
        if (!err && stat.isDirectory() && fs.existsSync(path.join(file, 'index.html'))) return fs.stat(path.join(file, 'index.html'), (e, st) => (e ? (res.writeHead(404), res.end()) : send(req, res, path.join(file, 'index.html'), st)));
        if (path.extname(rel)) { res.writeHead(404, SECURITY); return res.end('Not found'); }   // a missing file is a 404, a page route is the app
        const index = path.join(root, 'index.html');
        fs.stat(index, (e, st) => (e ? (res.writeHead(404), res.end('Not found')) : send(req, res, index, st)));
    });
}).listen(port, '0.0.0.0', () => console.log(`serving ${root} on ${port}`));
