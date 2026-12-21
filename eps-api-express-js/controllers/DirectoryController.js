const { DirectoryEntry } = require('../models');
const { logActivity } = require('../utils/activityLog');
const { emitChanged } = require('../utils/realtime');

const manages = (req) => ['super', 'admin'].includes(req.role);
const refuse = (res, message, status = 400) => res.status(status).json({ message });
const findRow = (req) => DirectoryEntry.findByPk(parseInt(req.params.id, 10) || 0);

// What the form sent, checked. Returns { values } or { problem }.
const read = (body) => {
    const name = String(body.name || '').trim();
    const category = String(body.category || '').trim().toLowerCase();
    // several numbers are kept as "a / b"
    const numbers = String(body.numbers || '').split(/[\/,;\n]+/).map((n) => n.trim()).filter(Boolean);
    const description = String(body.description || '').trim();
    const address = String(body.address || '').trim();
    const sortOrder = parseInt(body.sortOrder, 10) || 0;
    if (!name) return { problem: 'A name is required.' };
    if (name.length > 120) return { problem: 'The name is too long (120 characters at most).' };
    if (!DirectoryEntry.CATEGORIES.includes(category)) return { problem: 'Choose a category.' };
    if (!numbers.length) return { problem: 'Add at least one number.' };
    if (numbers.some((n) => !/^[0-9+()\- ]{3,30}$/.test(n) || n.replace(/\D/g, '').length < 3)) {
        return { problem: 'A number may only have digits, spaces, +, - and brackets (at least 3 digits).' };
    }
    if (numbers.join(' / ').length > 200) return { problem: 'Too many numbers for one entry.' };
    if (description.length > 255) return { problem: 'The description is too long (255 characters at most).' };
    if (address.length > 200) return { problem: 'The address is too long (200 characters at most).' };
    return {
        values: {
            name, category, numbers: numbers.join(' / '), description: description || null, address: address || null,
            sortOrder: Math.min(Math.max(sortOrder, 0), 999),
        },
    };
};

const changed = (req, entry, action, words) => {
    logActivity({
        module: 'directory', entityId: entry.id, action,
        actorId: req.userId, actorRole: req.role,
        description: `${words} directory entry "${entry.name}"`,
    });
    emitChanged('directory', action);
};

exports.list = async (req, res) => {
    try {
        const entries = await DirectoryEntry.findAll({
            where: manages(req) ? {} : { isActive: true },
            order: [['sortOrder', 'ASC'], ['name', 'ASC']],
        });
        res.json({ data: entries });
    } catch (error) {
        console.error('Error listing the directory:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.create = async (req, res) => {
    const { values, problem } = read(req.body);
    if (problem) return refuse(res, problem);
    try {
        const entry = await DirectoryEntry.create({ ...values, isActive: String(req.body.isActive ?? 'true') !== 'false' });
        changed(req, entry, 'created', 'Added');
        res.status(201).json({ message: 'Entry added to the directory.', entry });
    } catch (error) {
        console.error('Error adding a directory entry:', error);
        refuse(res, 'The entry could not be saved.', 500);
    }
};

exports.update = async (req, res) => {
    const { values, problem } = read(req.body);
    if (problem) return refuse(res, problem);
    try {
        const entry = await findRow(req);
        if (!entry) return refuse(res, 'Entry not found.', 404);
        await entry.update(values);
        changed(req, entry, 'updated', 'Updated');
        res.json({ message: 'Entry updated.', entry });
    } catch (error) {
        console.error('Error updating a directory entry:', error);
        refuse(res, 'The entry could not be saved.', 500);
    }
};

const show = (isActive) => async (req, res) => {
    try {
        const entry = await findRow(req);
        if (!entry) return refuse(res, 'Entry not found.', 404);
        await entry.update({ isActive });
        changed(req, entry, isActive ? 'enabled' : 'disabled', isActive ? 'Showed' : 'Hid');
        res.json({ message: isActive ? 'Entry is now shown to citizens.' : 'Entry hidden from citizens.', entry });
    } catch (error) {
        console.error('Error showing or hiding a directory entry:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.enable = show(true);
exports.disable = show(false);
