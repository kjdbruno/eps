// "The system is being restored": while a backup is put back, every other request is answered with a short 503 (the data is half
// way between two states), except the Maintenance page's own status calls, which show the progress.
let active = false;
let since = null;

exports.begin = () => { active = true; since = new Date(); };
exports.end = () => { active = false; since = null; };
exports.isActive = () => active;
exports.since = () => since;

exports.middleware = (req, res, next) => {
    if (!active) return next();
    const url = String(req.originalUrl || req.url || '').split('?')[0].toLowerCase();
    if (url.startsWith('/api/maintenance') || url === '/api/health') return next();
    res.set('Retry-After', '60');
    return res.status(503).json({ message: 'The system is being restored from a backup. Please try again in a few minutes.' });
};
