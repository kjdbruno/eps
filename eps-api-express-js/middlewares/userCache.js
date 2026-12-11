// Keeps the answer of a staff GET (dashboard figures, report tables, the left-menu badge counts) for a few seconds, PER SIGNED-IN ACCOUNT.
// Dashboards are opened and refreshed by many people at once and each answer costs many queries; a few seconds of reuse takes that load
// off the database without anyone noticing.
//
// Place it AFTER verifyToken: the key is account + role + address, so one person can never be served another person's answer.
// Only a successful GET is kept. Any other method (POST/PUT/DELETE) by the same account throws that account's kept answers away, so a
// change a person just made (e.g. "mark as seen") shows up on their very next read.
const MAX_ENTRIES = 500;

module.exports = (seconds) => {
    const entries = new Map(); // `${userId}|${role}|${url}` -> { body, expires }
    return (req, res, next) => {
        const prefix = `${req.userId}|${req.role}|`;
        if (req.method !== 'GET') {
            for (const key of entries.keys()) if (key.startsWith(prefix)) entries.delete(key);
            return next();
        }
        const key = prefix + req.originalUrl;
        const hit = entries.get(key);
        if (hit && hit.expires > Date.now()) {
            res.set('X-Cache', 'HIT');
            return res.status(200).json(hit.body);
        }
        const json = res.json.bind(res);
        res.json = (body) => {
            if (res.statusCode === 200) {
                if (entries.size >= MAX_ENTRIES) entries.delete(entries.keys().next().value);
                entries.set(key, { body, expires: Date.now() + seconds * 1000 });
            }
            return json(body);
        };
        next();
    };
};
