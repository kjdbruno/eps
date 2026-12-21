const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const sharp = require('sharp');
const { Op, fn, col } = require('sequelize');
const { Announcement, AnnouncementLike } = require('../models');
const uploadsDir = require('../utils/uploadsDir');
const { logActivity } = require('../utils/activityLog');
const { emitChanged, getIo } = require('../utils/realtime');
const { notifyAllCitizens } = require('../utils/notifyCitizens');

// the staff who manage announcements also see the hidden ones
const manages = (req) => ['super', 'admin'].includes(req.role);
const refuse = (res, message, status = 400) => res.status(status).json({ message });
const findRow = (req) => Announcement.findByPk(parseInt(req.params.id, 10) || 0);

// What the form sent, checked. Returns { values } or { problem }.
const read = (body) => {
    const title = String(body.title || '').trim();
    const text = String(body.body || '').trim();
    const category = String(body.category || 'news').trim().toLowerCase();
    const place = String(body.place || '').trim();
    const eventDate = String(body.eventDate || '').trim();
    if (!title) return { problem: 'A title is required.' };
    if (title.length > 150) return { problem: 'The title is too long (150 characters at most).' };
    if (!text) return { problem: 'Write what the announcement is about.' };
    if (text.length > 5000) return { problem: 'The text is too long (5,000 characters at most).' };
    if (!Announcement.CATEGORIES.includes(category)) return { problem: 'Choose a category.' };
    if (place.length > 120) return { problem: 'The place is too long (120 characters at most).' };
    if (eventDate && !/^\d{4}-\d{2}-\d{2}$/.test(eventDate)) return { problem: 'The date is not valid.' };
    return { values: { title, body: text, category, place: place || null, eventDate: eventDate || null } };
};

const savePicture = async (buffer) => {
    const dir = path.join(uploadsDir, 'announcements');
    await fs.promises.mkdir(dir, { recursive: true });
    const name = `ann-${Date.now()}-${crypto.randomBytes(4).toString('hex')}.jpg`;
    await sharp(buffer)
        .rotate() // upright, whichever way the phone was held
        .resize({ width: 1600, height: 1600, fit: 'inside', withoutEnlargement: true })
        .flatten({ background: '#ffffff' })
        .jpeg({ quality: 82 })
        .toFile(path.join(dir, name));
    return `/uploads/announcements/${name}`;
};

const removePicture = (image) => {
    if (!image || !image.startsWith('/uploads/announcements/')) return;
    fs.promises.unlink(path.join(uploadsDir, 'announcements', path.basename(image))).catch(() => {});
};

// with how many hearted it and whether the person asking did
const withLikes = async (rows, userId) => {
    const ids = rows.map((r) => r.id);
    if (!ids.length) return [];
    const counts = await AnnouncementLike.findAll({
        where: { announcementId: ids }, attributes: ['announcementId', [fn('COUNT', col('id')), 'n']], group: ['announcementId'], raw: true,
    });
    const mine = userId
        ? await AnnouncementLike.findAll({ where: { announcementId: ids, userId }, attributes: ['announcementId'], raw: true })
        : [];
    const byId = new Map(counts.map((c) => [c.announcementId, Number(c.n)]));
    const liked = new Set(mine.map((m) => m.announcementId));
    return rows.map((r) => {
        const { createdBy, notifiedAt, ...shown } = r.toJSON();
        return { ...shown, likeCount: byId.get(r.id) || 0, liked: liked.has(r.id) };
    });
};

// Tell the citizens once, the first time it is published. Marked before sending, so two quick saves cannot send twice.
const announce = async (announcement) => {
    if (!announcement.isActive || announcement.notifiedAt) return false;
    const [claimed] = await Announcement.update({ notifiedAt: new Date() }, { where: { id: announcement.id, notifiedAt: null } });
    if (!claimed) return false;
    // in the background: the person who published does not wait for every phone
    notifyAllCitizens(getIo(), { content: `New announcement: ${announcement.title}`, link: `announcement:${announcement.id}` });
    return true;
};

const changed = (req, announcement, action, words) => {
    logActivity({
        module: 'announcement', entityId: announcement.id, action,
        actorId: req.userId, actorRole: req.role,
        description: `${words} announcement "${announcement.title}"`,
    });
    emitChanged('announcement', action);
};

exports.list = async (req, res) => {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 20, 1), 100);
    const offset = Math.max(parseInt(req.query.offset, 10) || 0, 0);
    const search = String(req.query.search || '').trim().slice(0, 100);
    const category = String(req.query.category || '').toLowerCase();

    const where = {};
    if (!manages(req)) where.isActive = true;
    if (Announcement.CATEGORIES.includes(category)) where.category = category;
    if (search) {
        const like = `%${search.replace(/[\\%_]/g, '\\$&')}%`;
        where[Op.or] = [{ title: { [Op.like]: like } }, { body: { [Op.like]: like } }, { place: { [Op.like]: like } }];
    }
    try {
        const { rows, count } = await Announcement.findAndCountAll({
            where, limit, offset, order: [['createdAt', 'DESC'], ['id', 'DESC']],
        });
        res.json({ data: await withLikes(rows, req.userId), total: count });
    } catch (error) {
        console.error('Error listing announcements:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.get = async (req, res) => {
    try {
        const row = await findRow(req);
        if (!row || (!row.isActive && !manages(req))) return refuse(res, 'That announcement is no longer available.', 404);
        const [shown] = await withLikes([row], req.userId);
        res.json(shown);
    } catch (error) {
        console.error('Error reading an announcement:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.create = async (req, res) => {
    const { values, problem } = read(req.body);
    if (problem) return refuse(res, problem);
    let image = null;
    try {
        if (req.file) image = await savePicture(req.file.buffer);
        const publish = String(req.body.isActive ?? 'true') !== 'false';
        const row = await Announcement.create({ ...values, image, isActive: publish, createdBy: req.userId });
        changed(req, row, 'created', 'Added');
        const sent = await announce(row);
        res.status(201).json({
            message: sent ? 'Announcement published. Citizens are being notified.' : 'Announcement saved as hidden.',
            announcement: row,
        });
    } catch (error) {
        removePicture(image);
        console.error('Error creating an announcement:', error);
        refuse(res, 'The announcement could not be saved.', 500);
    }
};

exports.update = async (req, res) => {
    const { values, problem } = read(req.body);
    if (problem) return refuse(res, problem);
    let image = null;
    try {
        const row = await findRow(req);
        if (!row) return refuse(res, 'Announcement not found.', 404);
        const before = row.image;
        if (req.file) image = await savePicture(req.file.buffer);
        const next = image || (String(req.body.removeImage) === 'true' ? null : before);
        await row.update({ ...values, image: next });
        if (next !== before) removePicture(before);
        changed(req, row, 'updated', 'Updated');
        res.json({ message: 'Announcement updated.', announcement: row });
    } catch (error) {
        removePicture(image);
        console.error('Error updating an announcement:', error);
        refuse(res, 'The announcement could not be saved.', 500);
    }
};

const publishState = (isActive) => async (req, res) => {
    try {
        const row = await findRow(req);
        if (!row) return refuse(res, 'Announcement not found.', 404);
        await row.update({ isActive });
        changed(req, row, isActive ? 'enabled' : 'disabled', isActive ? 'Published' : 'Hid');
        const sent = isActive ? await announce(row) : false;
        const message = !isActive ? 'Announcement hidden.'
            : sent ? 'Announcement published. Citizens are being notified.' : 'Announcement shown again.';
        res.json({ message, announcement: row });
    } catch (error) {
        console.error('Error showing or hiding an announcement:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.enable = publishState(true);
exports.disable = publishState(false);

// the heart on a card: a second press takes it back
exports.like = async (req, res) => {
    try {
        const row = await findRow(req);
        if (!row || !row.isActive) return refuse(res, 'That announcement is no longer available.', 404);
        const removed = await AnnouncementLike.destroy({ where: { announcementId: row.id, userId: req.userId } });
        if (!removed) await AnnouncementLike.findOrCreate({ where: { announcementId: row.id, userId: req.userId } });
        const likeCount = await AnnouncementLike.count({ where: { announcementId: row.id } });
        res.json({ liked: !removed, likeCount });
    } catch (error) {
        console.error('Error liking an announcement:', error);
        refuse(res, 'Server error.', 500);
    }
};
