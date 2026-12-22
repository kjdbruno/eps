// Parts of the system the Superadmin can switch off for the mobile app (Preference > Features). A feature with no row is on.
// Read often (every SOS, every phone that opens), so the answer is kept for a few seconds and dropped when it is changed here.
const { AppSetting } = require('../models');

const FEATURES = {
    feedback: {
        label: 'Feedback',
        description: 'Citizens send feedback and follow it: the new-feedback form, the replies to the offices, rating a response and the public feed.',
        whenOff: 'Feedback becomes read-only: the feedback already sent, its replies and the public feed can still be read, but nobody can file feedback, reply, rate or cancel, and the staff desk cannot receive, respond, assign or close either (Superadmin is not held back). The apps show a read-only banner.',
    },
    discussion: {
        label: 'Discussion',
        description: 'The discussions the city opens for residents to read and comment on.',
        whenOff: 'Discussions become read-only: they and their comments can still be read, but nobody can comment, open, close or change one (Superadmin is not held back). The apps show a read-only banner.',
    },
    survey: {
        label: 'Survey',
        description: 'The surveys residents answer in the apps.',
        whenOff: 'Surveys become read-only: they and their results can still be read, but nobody can answer, open, close or change one (Superadmin is not held back). The apps show a read-only banner.',
    },
    announcement: {
        label: 'Announcement',
        description: 'The announcements the city publishes, which citizens can read and like.',
        whenOff: 'Announcements become read-only: they can still be read, but nobody can like, write or change one (Superadmin is not held back). The apps show a read-only banner.',
    },
    directory: {
        label: 'Directory',
        description: 'The hotlines and offices directory citizens can call from the apps.',
        whenOff: 'The Directory becomes read-only: the hotlines can still be read and called, but the entries cannot be added or changed (Superadmin is not held back). The apps show a read-only banner.',
    },
    csm: {
        label: 'CSM',
        description: 'The satisfaction (CSM) rating the feedback kiosk collects from clients.',
        whenOff: 'CSM becomes read-only: the ratings collected and the CSM Report can still be read, but the kiosk takes no new rating and no CSM report can be keyed in (Superadmin is not held back). The kiosk and the staff app show a read-only banner.',
    },
    sos: {
        label: 'SOS',
        description: 'The SOS button of the mobile app: citizens send an emergency alert with their position to the dispatcher.',
        whenOff: 'The SOS button stays but says SOS is currently disabled (with a Call 911 button) and a new SOS is refused. An alert that is already open can still be answered by the dispatcher and cancelled by the citizen. Past alerts stay on file.',
    },
};

// the order of the staff menu
const ORDER = ['sos', 'csm', 'feedback', 'discussion', 'survey', 'announcement', 'directory'];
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
    return ORDER.map((key) => [key, FEATURES[key]]).map(([key, info]) => {
        const row = rows.get(`feature.${key}`);
        return { key, ...info, enabled: row ? row.value !== 'off' : true, changedAt: row ? row.updatedAt : null, changedBy: row ? row.updatedBy : null };
    });
};

module.exports = { FEATURES, isEnabled, flags, setEnabled, details };
