'use strict';
// Serves one built web app (a folder of static files) with "history" routing: any path that is not a file answers with index.html.
//   node serve.js <folder> <port>
// No dependencies: it is all that runs on the server for the three web apps (the build files are the only thing there).
const http = require('http');
const fs = require('fs');
const path = require('path');

const root = path.resolve(process.argv[2] || '.');
const port = parseInt(process.argv[3] || '8080', 10);
const TYPES = {
    '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png',
    '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.webp': 'image/webp', '.ico': 'image/x-icon',
    '.woff': 'font/woff', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.map': 'application/json', '.txt': 'text/plain; charset=utf-8',
    '.webmanifest': 'application/manifest+json',
};

const send = (res, file, status = 200) => {
    const ext = path.extname(file).toLowerCase();
    const headers = { 'Content-Type': TYPES[ext] || 'application/octet-stream', 'X-Content-Type-Options': 'nosniff' };
    // built file names carry a hash: keep them for good; index.html must always be fetched again
    headers['Cache-Control'] = ext === '.html' ? 'no-cache' : (/[\\/]assets[\\/]/.test(file) ? 'public, max-age=31536000, immutable' : 'public, max-age=3600');
    res.writeHead(status, headers);
    fs.createReadStream(file).on('error', () => res.end()).pipe(res);
};

http.createServer((req, res) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') { res.writeHead(405, { Allow: 'GET, HEAD' }); return res.end(); }
    let rel;
    try { rel = decodeURIComponent(new URL(req.url, 'http://x').pathname); } catch { res.writeHead(400); return res.end(); }
    const file = path.join(root, path.normalize(rel));
    if (file !== root && !file.startsWith(root + path.sep)) { res.writeHead(403); return res.end(); }
    fs.stat(file, (err, stat) => {
        if (!err && stat.isFile()) return send(res, file);
        if (!err && stat.isDirectory() && fs.existsSync(path.join(file, 'index.html'))) return send(res, path.join(file, 'index.html'));
        if (path.extname(rel)) { res.writeHead(404); return res.end('Not found'); }   // a missing file is a 404, a page route is the app
        send(res, path.join(root, 'index.html'));
    });
}).listen(port, '0.0.0.0', () => console.log(`serving ${root} on ${port}`));
