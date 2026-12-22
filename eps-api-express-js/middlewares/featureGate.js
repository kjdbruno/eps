// Lets the Superadmin's switches (Preference > Features, utils/appFeatures.js) take effect on the server: while a feature is off, what
// a CITIZEN (or anyone not signed in, like the kiosk) asks of it is refused. The staff who run the module (every role but the citizen)
// are never held back, so they can still manage it and read what is already there.
//
//   router.post('/:id/comment', validateApiKey, verifyToken, featureGate('discussion'), ...)
//
// Put it AFTER the middleware that sets req.role (verifyToken, softAuth), so staff are recognised.
const { isEnabled, FEATURES } = require('../utils/appFeatures');

const STAFF = ['super', 'admin', 'dispatcher', 'monitoring', 'workstation'];

module.exports = (key) => async (req, res, next) => {
    if (STAFF.includes(req.role)) return next();
    if (await isEnabled(key)) return next();
    const label = FEATURES[key] ? FEATURES[key].label : key;
    res.status(503).json({ message: `${label} is turned off for now.`, code: 'feature_disabled', feature: key });
};
