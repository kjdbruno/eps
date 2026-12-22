// Preference > Features (Superadmin): switches for parts of the mobile app. See utils/appFeatures.js.
const { FEATURES, flags, setEnabled, details } = require('../utils/appFeatures');
const { resolveActorLabel } = require('../utils/complaintHistory');
const { logActivity } = require('../utils/activityLog');

// what the phones ask when they open: only which features are on
exports.publicFlags = async (req, res) => {
    try {
        res.set('Cache-Control', 'no-store');
        res.json({ data: await flags() });
    } catch (error) {
        console.error('features:', error);
        res.status(500).json({ message: 'Could not read the settings.' });
    }
};

exports.list = async (req, res) => {
    try {
        const rows = await details();
        const data = await Promise.all(rows.map(async (row) => ({ ...row, changedBy: row.changedBy ? await resolveActorLabel(row.changedBy) : null })));
        res.json({ data });
    } catch (error) {
        console.error('features list:', error);
        res.status(500).json({ message: 'Could not load the features.' });
    }
};

const change = (enabled) => async (req, res) => {
    try {
        const key = req.params.key;
        if (!FEATURES[key]) return res.status(404).json({ message: 'There is no such feature.' });
        await setEnabled(key, enabled, req.userId);
        await logActivity({
            module: 'feature', entityId: null, action: enabled ? 'enabled' : 'disabled',
            actorId: req.userId, actorRole: req.role,
            description: `${enabled ? 'Turned on' : 'Turned off'} ${FEATURES[key].label} in the mobile app`,
        });
        res.json({ message: `${FEATURES[key].label} is now ${enabled ? 'on' : 'off'} in the mobile app.`, data: await details() });
    } catch (error) {
        console.error('feature change:', error);
        res.status(500).json({ message: 'Could not save that.' });
    }
};
exports.enable = change(true);
exports.disable = change(false);
