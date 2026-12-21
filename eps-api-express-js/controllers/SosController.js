// SOS alerts: a citizen raises one from the phone, the emergency dispatcher answers it.
//
// What goes over the live connection is only "alert 12 changed": every screen then asks for what it may see, so a
// citizen's name, number and position are never pushed to a socket.
const { Op } = require('sequelize');
const { sequelize, SosAlert, SosAlertLocation, User, Citizen, Notification, ActivityLog } = require('../models');
const { pushNotifications } = require('../utils/notifySocket');
const { getUserSocketIds } = require('../utils/connectedUsers');
const { resolveActorLabel } = require('../utils/complaintHistory');
const { resolvePeriodRange } = require('../utils/periodRange');
const { allKinds, kindsByCode, codeOf } = require('../utils/sosKinds');
const { summarise } = require('../utils/sosAnalytics');

const ACTIVE = ['open', 'acknowledged'];
// how many of their own the citizen's phone lists
const MINE_MAX = 50;
// who is told when an SOS arrives ('monitoring' may look, but is never called on)
const RESPONDERS = ['dispatcher', 'super', 'admin'];
const SOS_ROOM = 'sos';

// a trail point is kept when the phone has moved this far, or this long after the last one; and never more than this many
const TRAIL_METRES = 5;
const TRAIL_SECONDS = 60;
const TRAIL_MAX = 500;
// how long the phone is still told how its closed alert ended
const RECENT_MS = 30 * 60 * 1000;

// A line for the Report page's activity log. Not utils/activityLog: that one also tells EVERY connected screen that the
// module changed, and who is told about an SOS is narrower than that (see SOS_ROOM).
const record = async (req, alert, action, description) => {
    try {
        await ActivityLog.create({
            module: 'sos', entityId: alert.id, action, description,
            actorId: req.userId, actorRole: req.role, actorLabel: await resolveActorLabel(req.userId),
        });
    } catch (error) {
        console.error(`Failed to log activity (sos.${action}):`, error.message);
    }
};

const names = (user) => (user ? `${user.firstname || ''} ${user.lastname || ''}`.trim() : null);

const placeOf = (body) => {
    const { latitude, longitude, accuracy } = body || {};
    if (latitude === undefined || latitude === null || longitude === undefined || longitude === null) return null;
    return {
        latitude: Number(latitude),
        longitude: Number(longitude),
        accuracy: accuracy === undefined || accuracy === null ? null : Number(accuracy),
        locatedAt: new Date(),
    };
};

const metresBetween = (a, b) => {
    const rad = (d) => (d * Math.PI) / 180;
    const x = rad(b.longitude - a.longitude) * Math.cos(rad((a.latitude + b.latitude) / 2));
    const y = rad(b.latitude - a.latitude);
    return Math.sqrt(x * x + y * y) * 6371000;
};

const addToTrail = async (sosAlertId, place) => {
    const last = await SosAlertLocation.findOne({ where: { sosAlertId }, order: [['createdAt', 'DESC'], ['id', 'DESC']] });
    if (last) {
        const still = metresBetween(last, place) < TRAIL_METRES;
        if (still && Date.now() - new Date(last.createdAt).getTime() < TRAIL_SECONDS * 1000) return;
        if (await SosAlertLocation.count({ where: { sosAlertId } }) >= TRAIL_MAX) return;
    }
    await SosAlertLocation.create({
        sosAlertId, latitude: place.latitude, longitude: place.longitude, accuracy: place.accuracy,
    });
};

// what the citizen's own phone gets: no staff names
const forCitizen = (alert, kinds) => (alert ? {
    id: alert.id,
    status: alert.status,
    category: alert.category,
    kind: kinds.get(alert.category) || null,
    createdAt: alert.createdAt,
    acknowledgedAt: alert.acknowledgedAt,
    closedAt: alert.closedAt,
    latitude: alert.latitude,
    longitude: alert.longitude,
    locatedAt: alert.locatedAt,
} : null);

const people = [
    {
        model: User, as: 'citizenUser', attributes: ['id', 'firstname', 'lastname', 'avatar'],
        include: { model: Citizen, as: 'citizen', attributes: ['phoneNo', 'email'] },
    },
    { model: User, as: 'acknowledger', attributes: ['id', 'firstname', 'lastname'] },
    { model: User, as: 'closer', attributes: ['id', 'firstname', 'lastname', 'role'] },
];

const forStaff = (alert, kinds) => ({
    ...forCitizen(alert, kinds),
    accuracy: alert.accuracy,
    closeNote: alert.closeNote,
    citizen: {
        id: alert.userId,
        name: names(alert.citizenUser) || 'Citizen',
        phoneNo: alert.citizenUser?.citizen?.phoneNo || null,
        email: alert.citizenUser?.citizen?.email || null,
    },
    acknowledgedBy: names(alert.acknowledger),
    closedBy: alert.status === 'cancelled' ? null : names(alert.closer),
});

module.exports = (io) => {
    const changed = (alert, reason) => {
        try {
            io.to(SOS_ROOM).emit('sos:changed', { id: alert.id, reason });
            getUserSocketIds(alert.userId).forEach((socketId) => io.to(socketId).emit('data:changed', { module: 'sos', reason }));
        } catch (error) {
            console.error('Failed to broadcast an SOS change:', error.message);
        }
    };

    const tell = async (receiverIds, content, link) => {
        for (const receiverId of receiverIds) {
            try {
                await Notification.create({ receiverId, content, link });
                await pushNotifications(io, receiverId);
            } catch (error) {
                console.error('Failed to notify about an SOS:', error.message);
            }
        }
    };

    const tellResponders = async (content, link) => {
        const rows = await User.findAll({ where: { role: { [Op.in]: RESPONDERS }, isActive: true }, attributes: ['id'], raw: true });
        await tell(rows.map((r) => r.id), content, link);
    };

    const citizenName = async (userId) => names(await User.findByPk(userId, { attributes: ['firstname', 'lastname'] })) || 'a citizen';

    const fail = (res, error, what) => {
        console.error(`SOS ${what} failed:`, error);
        return res.status(500).json({ message: 'Server error.' });
    };

    const staffView = async (id) => SosAlert.findByPk(id, { include: people });

    return {
        // Raising an SOS twice is the same SOS: the one that is open is returned, moved to where the phone is now.
        create: async (req, res) => {
            try {
                const place = placeOf(req.body);
                const category = await codeOf(req.body.category);
                const { alert, isNew } = await sequelize.transaction(async (transaction) => {
                    // the account is locked for the moment, so two taps cannot open two alerts
                    await User.findByPk(req.userId, { transaction, lock: transaction.LOCK.UPDATE, attributes: ['id'] });
                    const open = await SosAlert.findOne({ where: { userId: req.userId, status: ACTIVE }, transaction });
                    if (open) {
                        if (place || category) await open.update({ ...(place || {}), ...(category ? { category } : {}) }, { transaction });
                        return { alert: open, isNew: false };
                    }
                    return { alert: await SosAlert.create({ userId: req.userId, category, ...(place || {}) }, { transaction }), isNew: true };
                });
                if (place) await addToTrail(alert.id, place);
                const kinds = await kindsByCode();
                res.status(isNew ? 201 : 200).json({ data: forCitizen(alert, kinds) });
                changed(alert, isNew ? 'new' : 'location');
                if (isNew) {
                    const name = await citizenName(req.userId);
                    const kind = category ? ` (${kinds.get(category)?.label})` : '';
                    await tellResponders(`SOS from ${name}${kind}. Open the SOS page now.`, `sos:${alert.id}`);
                    await record(req, alert, 'raised', `SOS #${alert.id} raised`);
                }
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'create');
            }
        },

        // the citizen's own: the one that is open, or one that was closed a short while ago
        mine: async (req, res) => {
            try {
                const alert = await SosAlert.findOne({ where: { userId: req.userId, status: ACTIVE }, order: [['id', 'DESC']] })
                    || await SosAlert.findOne({
                        where: { userId: req.userId, closedAt: { [Op.gte]: new Date(Date.now() - RECENT_MS) } },
                        order: [['id', 'DESC']],
                    });
                res.json({ data: forCitizen(alert, await kindsByCode()) });
            } catch (error) {
                fail(res, error, 'mine');
            }
        },

        // the citizen's own past and present alerts, newest first
        history: async (req, res) => {
            try {
                const rows = await SosAlert.findAll({
                    where: { userId: req.userId }, order: [['createdAt', 'DESC'], ['id', 'DESC']], limit: MINE_MAX,
                });
                const kinds = await kindsByCode();
                res.json({ data: rows.map((row) => forCitizen(row, kinds)) });
            } catch (error) {
                fail(res, error, 'history');
            }
        },

        // picked or changed after the SOS was sent: an empty one takes it back
        category: async (req, res) => {
            try {
                const alert = await SosAlert.findOne({ where: { id: req.params.id, userId: req.userId } });
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                const category = await codeOf(req.body.category);
                const changes = ACTIVE.includes(alert.status) && alert.category !== category;
                if (changes) await alert.update({ category });
                res.json({ data: forCitizen(alert, await kindsByCode()) });
                if (changes) changed(alert, 'category');
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'category');
            }
        },

        location: async (req, res) => {
            try {
                const alert = await SosAlert.findOne({ where: { id: req.params.id, userId: req.userId } });
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                // a closed alert takes no more positions; the phone learns from the answer that it is over
                if (!ACTIVE.includes(alert.status)) return res.json({ data: forCitizen(alert, await kindsByCode()) });
                const place = placeOf(req.body);
                await alert.update(place);
                await addToTrail(alert.id, place);
                res.json({ data: forCitizen(alert, await kindsByCode()) });
                changed(alert, 'location');
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'location');
            }
        },

        cancel: async (req, res) => {
            try {
                const [count] = await SosAlert.update(
                    { status: 'cancelled', closedAt: new Date(), closedBy: req.userId },
                    { where: { id: req.params.id, userId: req.userId, status: ACTIVE } },
                );
                const alert = await SosAlert.findOne({ where: { id: req.params.id, userId: req.userId } });
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                res.json({ data: forCitizen(alert, await kindsByCode()) });
                if (!count) return;
                changed(alert, 'cancelled');
                const name = await citizenName(req.userId);
                // still worth a call: a cancel is not always made freely
                await tellResponders(`SOS from ${name} was cancelled by them. Call to make sure they are safe.`, `sos:${alert.id}`);
                await record(req, alert, 'cancelled', `SOS #${alert.id} cancelled by the citizen`);
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'cancel');
            }
        },

        // view=active (what waits, unanswered first) or view=history (the ended ones: the last 100, or with
        // period=week|month|year&year= the ones raised in that time). The open ones are never narrowed by a date.
        list: async (req, res) => {
            try {
                const history = req.query.view === 'history';
                const range = history && req.query.period ? resolvePeriodRange(req.query.period, req.query.year) : null;
                const rows = await SosAlert.findAll({
                    where: {
                        status: history ? ['resolved', 'cancelled'] : ACTIVE,
                        ...(range ? { createdAt: { [Op.between]: [range.since, range.until] } } : {}),
                    },
                    include: people,
                    order: history
                        ? [['closedAt', 'DESC']]
                        : [[sequelize.literal("`SosAlert`.`status` = 'open'"), 'DESC'], ['createdAt', 'DESC']],
                    ...(history ? { limit: range ? 500 : 100 } : {}),
                });
                const kinds = await kindsByCode();
                res.json({ data: rows.map((row) => forStaff(row, kinds)), ...(range ? { range: { period: range.period, year: range.year, label: range.label } } : {}) });
            } catch (error) {
                fail(res, error, 'list');
            }
        },

        // the kinds of help: a citizen is offered the ones switched on, the staff see all of them
        categories: async (req, res) => {
            try {
                const kinds = await allKinds();
                res.json({ data: req.role === 'citizen' ? kinds.filter((k) => k.isActive) : kinds });
            } catch (error) {
                fail(res, error, 'categories');
            }
        },

        // the figures for the charts: the alerts raised in the chosen week, month or year
        analytics: async (req, res) => {
            try {
                const range = resolvePeriodRange(req.query.period || 'year', req.query.year);
                const rows = await SosAlert.findAll({
                    where: { createdAt: { [Op.between]: [range.since, range.until] } },
                    attributes: ['status', 'category', 'latitude', 'createdAt', 'acknowledgedAt', 'closedAt', 'closeNote'],
                    raw: true,
                });
                res.json({
                    ...summarise(rows, await kindsByCode(), range),
                    range: { period: range.period, year: range.year, label: range.label },
                });
            } catch (error) {
                fail(res, error, 'analytics');
            }
        },

        detail: async (req, res) => {
            try {
                const alert = await staffView(req.params.id);
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                const trail = await SosAlertLocation.findAll({
                    where: { sosAlertId: alert.id },
                    attributes: ['latitude', 'longitude', 'accuracy', 'createdAt'],
                    order: [['createdAt', 'ASC'], ['id', 'ASC']],
                });
                res.json({ data: { ...forStaff(alert, await kindsByCode()), trail } });
            } catch (error) {
                fail(res, error, 'detail');
            }
        },

        acknowledge: async (req, res) => {
            try {
                const [count] = await SosAlert.update(
                    { status: 'acknowledged', acknowledgedAt: new Date(), acknowledgedBy: req.userId },
                    { where: { id: req.params.id, status: 'open' } },
                );
                const alert = await staffView(req.params.id);
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                const kinds = await kindsByCode();
                if (!count) return res.status(409).json({ message: 'This SOS was already answered or closed.', data: forStaff(alert, kinds) });
                res.json({ data: forStaff(alert, kinds) });
                changed(alert, 'acknowledged');
                await tell([alert.userId], 'A dispatcher has seen your SOS.', `sos:${alert.id}`);
                await record(req, alert, 'acknowledged', `Acknowledged SOS #${alert.id}`);
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'acknowledge');
            }
        },

        resolve: async (req, res) => {
            try {
                const [count] = await SosAlert.update(
                    { status: 'resolved', closedAt: new Date(), closedBy: req.userId, closeNote: req.body.note || null },
                    { where: { id: req.params.id, status: ACTIVE } },
                );
                const alert = await staffView(req.params.id);
                if (!alert) return res.status(404).json({ message: 'SOS not found.' });
                const kinds = await kindsByCode();
                if (!count) return res.status(409).json({ message: 'This SOS is already closed.', data: forStaff(alert, kinds) });
                res.json({ data: forStaff(alert, kinds) });
                changed(alert, 'resolved');
                await tell([alert.userId], 'Your SOS was closed by the dispatcher.', `sos:${alert.id}`);
                await record(req, alert, 'resolved', `Resolved SOS #${alert.id}`);
            } catch (error) {
                if (res.headersSent) console.error('SOS follow-up failed:', error);
                else fail(res, error, 'resolve');
            }
        },
    };
};
