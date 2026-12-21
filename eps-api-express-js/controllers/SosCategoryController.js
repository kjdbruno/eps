// Preference → SOS categories: the kinds of help a citizen can pick when raising an SOS.
const { Op } = require('sequelize');
const { sequelize, SosCategory, SosAlert } = require('../models');
const { logActivity } = require('../utils/activityLog');
const { ORDER } = require('../utils/sosKinds');

const refuse = (res, message, status = 400, path) => res.status(status).json({
    message, ...(path ? { errors: [{ type: 'manual', value: '', msg: message, path, location: 'body' }] } : {}),
});
const findRow = (req) => SosCategory.findByPk(parseInt(req.params.id, 10) || 0);

// What the form sent, checked. Returns { values } or { problem, path }.
const read = (body) => {
    const label = String(body.label || '').trim().replace(/\s+/g, ' ');
    const icon = String(body.icon || '').trim();
    const color = String(body.color || '').trim().toUpperCase();
    const sortOrder = parseInt(body.sortOrder, 10) || 0;
    if (!label) return { problem: 'A name is required.', path: 'label' };
    if (label.length > 30) return { problem: 'The name is too long (30 characters at most).', path: 'label' };
    if (!SosCategory.ICONS.includes(icon)) return { problem: 'Choose a sign.', path: 'icon' };
    if (!/^#[0-9A-F]{6}$/.test(color)) return { problem: 'Choose a colour.', path: 'color' };
    return { values: { label, icon, color, sortOrder: Math.min(Math.max(sortOrder, 0), 999) } };
};

const taken = async (label, id) => !!(await SosCategory.findOne({ where: { label, ...(id ? { id: { [Op.ne]: id } } : {}) } }));

// a short code from the name, with a number after it when that one is in use
const codeFor = async (label) => {
    const base = label.toLowerCase().replace(/[^a-z0-9]+/g, '').slice(0, 15) || 'kind';
    for (let n = 1; ; n++) {
        const code = n === 1 ? base : `${base.slice(0, 15 - String(n).length)}${n}`;
        if (!(await SosCategory.findOne({ where: { code } }))) return code;
    }
};

const changed = (req, kind, action, words) => logActivity({
    module: 'soscategory', entityId: kind.id, action,
    actorId: req.userId, actorRole: req.role,
    description: `${words} SOS category "${kind.label}"`,
});

// each with how many alerts have been of that kind
exports.list = async (req, res) => {
    try {
        const [rows, counts] = await Promise.all([
            SosCategory.findAll({ order: ORDER }),
            SosAlert.findAll({ attributes: ['category', [sequelize.fn('COUNT', sequelize.col('id')), 'n']], group: ['category'], raw: true }),
        ]);
        const used = new Map(counts.map((c) => [c.category, Number(c.n)]));
        res.json(rows.map((row) => ({ ...row.toJSON(), used: used.get(row.code) || 0 })));
    } catch (error) {
        console.error('Error listing the SOS categories:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.create = async (req, res) => {
    const { values, problem, path } = read(req.body);
    if (problem) return refuse(res, problem, 400, path);
    try {
        if (await taken(values.label)) return refuse(res, 'There is already a category with that name.', 403, 'label');
        const category = await SosCategory.create({ ...values, code: await codeFor(values.label) });
        await changed(req, category, 'created', 'Added');
        res.status(201).json({ message: 'Category added.', category: { ...category.toJSON(), used: 0 } });
    } catch (error) {
        console.error('Error adding an SOS category:', error);
        refuse(res, 'The category could not be saved.', 500);
    }
};

exports.update = async (req, res) => {
    const { values, problem, path } = read(req.body);
    if (problem) return refuse(res, problem, 400, path);
    try {
        const category = await findRow(req);
        if (!category) return refuse(res, 'Category not found.', 404);
        if (await taken(values.label, category.id)) return refuse(res, 'There is already a category with that name.', 403, 'label');
        await category.update(values);
        await changed(req, category, 'updated', 'Updated');
        res.json({ message: 'Category updated.', category: category.toJSON() });
    } catch (error) {
        console.error('Error updating an SOS category:', error);
        refuse(res, 'The category could not be saved.', 500);
    }
};

// switched off, it is no longer offered; the alerts that were of that kind still say so
const offer = (isActive) => async (req, res) => {
    try {
        const category = await findRow(req);
        if (!category) return refuse(res, 'Category not found.', 404);
        await category.update({ isActive });
        await changed(req, category, isActive ? 'enabled' : 'disabled', isActive ? 'Enabled' : 'Disabled');
        res.json({
            message: isActive ? 'Citizens can pick this category again.' : 'Citizens can no longer pick this category.',
            category: category.toJSON(),
        });
    } catch (error) {
        console.error('Error enabling or disabling an SOS category:', error);
        refuse(res, 'Server error.', 500);
    }
};

exports.enable = offer(true);
exports.disable = offer(false);
