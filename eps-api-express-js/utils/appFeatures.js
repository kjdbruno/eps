// Parts of the system the Superadmin can switch off for the mobile app (Preference > Features). A feature with no row is on.
// Read often (every SOS, every phone that opens), so the answer is kept for a few seconds and dropped when it is changed here.
const { AppSetting } = require('../models');

const FEATURES = {
    sos: {
        label: 'SOS',
        description: 'The SOS button of the mobile app: citizens send an emergency alert with their position to the dispatcher.',
        whenOff: 'The SOS button is hidden in the app and a new SOS is refused. An alert that is already open can still be answered by the dispatcher and cancelled by the citizen. Past alerts stay on file.',
    },
};

const TTL_MS = 5000;
let cache = null;
let cachedAt = 0;

const load = async () => {
    if (cache && Date.now() - cachedAt < TTL_MS) return cache;
    const rows = await AppSetting.findAll();
    cache = new Map(rows.map((row) => [row.key, row]));
    cachedAt = Date.now();
    return cache;
};

const isEnabled = async (key) => {
    try {
        const row = (await load()).get(`feature.${key}`);
        return row ? row.value !== 'off' : true;
    } catch (error) {
        // the table is not there yet (a server from before this): everything stays on
        return true;
    }
};

// { sos: true, ... } for the phones
const flags = async () => {
    const out = {};
    for (const key of Object.keys(FEATURES)) out[key] = await isEnabled(key);
    return out;
};

const setEnabled = async (key, enabled, userId) => {
    await AppSetting.upsert({ key: `feature.${key}`, value: enabled ? 'on' : 'off', updatedBy: userId || null });
    cache = null;
};

// for the Preference page: each with its state and who last changed it
const details = async () => {
    cache = null;
    const rows = await load();
    return Object.entries(FEATURES).map(([key, info]) => {
        const row = rows.get(`feature.${key}`);
        return { key, ...info, enabled: row ? row.value !== 'off' : true, changedAt: row ? row.updatedAt : null, changedBy: row ? row.updatedBy : null };
    });
};

module.exports = { FEATURES, isEnabled, flags, setEnabled, details };
