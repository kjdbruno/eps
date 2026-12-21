// The kinds of help, as they are sent along with alerts. The list is a few rows long, so it is read when it is needed.
const { SosCategory } = require('../models');

const ORDER = [['sortOrder', 'ASC'], ['label', 'ASC']];

const shape = (row) => ({ code: row.code, label: row.label, icon: row.icon, color: row.color, isActive: !!row.isActive });

const allKinds = async () => (await SosCategory.findAll({ order: ORDER })).map(shape);

// every kind by its code, the switched-off ones too: past alerts keep their names
const kindsByCode = async () => new Map((await allKinds()).map((k) => [k.code, k]));

// The code to store for what a phone sent. A kind nobody knows, or one switched off, is dropped, never refused:
// the SOS matters more than its label.
const codeOf = async (value) => {
    if (!value || typeof value !== 'string') return null;
    const kind = await SosCategory.findOne({ where: { code: value, isActive: true }, attributes: ['code'] });
    return kind ? kind.code : null;
};

module.exports = { ORDER, shape, allKinds, kindsByCode, codeOf };
