// Lets the Superadmin's switches (Preference > Features, utils/appFeatures.js) take effect on the server. A feature that is OFF is
// read-only: everybody can still read it (lists, history, results), but nothing new can be written to it, by a citizen, a guest, the
// kiosk or the staff of any role, except the Superadmin, who is never held back.
//
//   router.use(featureGate.readOnly('discussion'));          // every POST/PUT/PATCH/DELETE of the router (reads stay open)
//   router.post('/x', verifyToken, featureGate('survey'), ...) // or one route, AFTER verifyToken so the role is known
const { isEnabled, FEATURES } = require('../utils/appFeatures');
const { softAuth } = require('./AuthMiddleware');

const refuse = (res, key) => {
    const label = FEATURES[key] ? FEATURES[key].label : key;
    res.status(503).json({ message: `${label} is currently disabled. It can be read, but nothing new can be added.`, code: 'feature_disabled', feature: key });
};

const gate = (key) => async (req, res, next) => {
    try {
        if (req.role === 'super') return next();
        if (await isEnabled(key)) return next();
        refuse(res, key);
    } catch (e) { next(e); }
};

const SAFE = ['GET', 'HEAD', 'OPTIONS'];

// For a whole router: the role is read here (softAuth) because the router's own verifyToken comes later. `except` lists the
// 'METHOD /path' pairs that only read something even though they are POSTs (an analysis, for example).
gate.readOnly = (key, except = []) => (req, res, next) => {
    if (SAFE.includes(req.method) || except.includes(`${req.method} ${req.path}`)) return next();
    softAuth(req, res, () => gate(key)(req, res, next));
};

module.exports = gate;
