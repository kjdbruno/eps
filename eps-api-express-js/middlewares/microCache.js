// Keeps the answer of a PUBLIC list (the offices and categories the kiosk and the portal show to every visitor, the public feed) for a
// few seconds, so a crowd opening the same page costs the database one query instead of one each.
//
// Only for answers that are the same for everybody: it is keyed by the address alone, so never put it on a route that depends on who
// is asking. Only a successful GET is kept. A change made by staff shows up within `seconds`.
const MAX_ENTRIES = 200;

module.exports = (seconds) => {
    const entries = new Map(); // url -> { body, expires }
    return (req, res, next) => {
        if (req.method !== 'GET') return next();
        const key = req.originalUrl;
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
