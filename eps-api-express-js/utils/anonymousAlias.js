// The name an anonymous feedback has for the staff: "Anonymous Elephant". It is drawn at random from the animals below, and a name
// is never given twice: only when every animal is in use does a second round start ("Elephant 2"). It is kept on the feedback
// (complaints.anonymousAlias, unique) so it reads the same on every screen and every day.
//
// One name per FEEDBACK, not per person: a citizen who files anonymously twice gets two animals, so the desk cannot tell that
// both came from the same person (that is what anonymous is for).
//
// The staff app shows the animal as a flat icon (a drawing, not a photo) from its own folder: eps-www-quasar-internal/public/animals/<slug>.svg
const { Op } = require('sequelize');
const { Complaint } = require('../models');

const ANIMALS = [
    'Elephant', 'Giraffe', 'Zebra', 'Lion', 'Tiger', 'Leopard', 'Cheetah', 'Panda', 'Koala', 'Kangaroo', 'Penguin', 'Dolphin',
    'Whale', 'Seal', 'Otter', 'Fox', 'Wolf', 'Bear', 'Deer', 'Rabbit', 'Squirrel', 'Hedgehog', 'Owl', 'Eagle',
    'Parrot', 'Flamingo', 'Peacock', 'Swan', 'Turtle', 'Frog', 'Hippo', 'Rhino', 'Camel', 'Llama', 'Monkey', 'Gorilla',
    'Lemur', 'Sloth', 'Raccoon', 'Beaver', 'Toucan', 'Pelican', 'Seahorse', 'Chameleon', 'Tarsier', 'Carabao', 'Hornbill', 'Crocodile',
];

// "Red Panda 2" -> "red-panda": the file name of the icon
const slug = (alias) => String(alias || '').replace(/\s+\d+$/, '').trim().toLowerCase().replace(/[^a-z]+/g, '-');

// the names still free, in the lowest round that has any
const freeNames = (used) => {
    for (let round = 1; ; round++) {
        const names = ANIMALS.map((a) => (round === 1 ? a : `${a} ${round}`)).filter((n) => !used.has(n));
        if (names.length) return names;
    }
};

const isDuplicate = (error) => error && (error.name === 'SequelizeUniqueConstraintError' || error.parent?.code === 'ER_DUP_ENTRY');

// Gives one anonymous feedback its animal (does nothing when it has one). `used` lets a batch share one look-up.
const assign = async (complaint, used) => {
    if (!complaint || !complaint.isAnonymous || complaint.anonymousAlias) return complaint && complaint.anonymousAlias;
    for (let attempt = 0; attempt < 6; attempt++) {
        const taken = used || new Set((await Complaint.findAll({ where: { anonymousAlias: { [Op.ne]: null } }, attributes: ['anonymousAlias'], raw: true })).map((r) => r.anonymousAlias));
        const names = freeNames(taken);
        const alias = names[Math.floor(Math.random() * names.length)];
        try {
            const [changed] = await Complaint.update({ anonymousAlias: alias }, { where: { id: complaint.id, anonymousAlias: null } });
            if (changed) { complaint.anonymousAlias = alias; used && used.add(alias); return alias; }
            const fresh = await Complaint.findByPk(complaint.id, { attributes: ['anonymousAlias'], raw: true });
            complaint.anonymousAlias = fresh && fresh.anonymousAlias;
            return complaint.anonymousAlias; // somebody else just gave it one
        } catch (error) {
            if (!isDuplicate(error)) throw error;
            used && used.add(alias); // taken a moment ago by another feedback: draw again
            if (!used) continue;
        }
    }
    throw new Error('no free animal name');
};

// At start-up: gives a name to the anonymous feedback that has none (those filed before this existed). Quick when there is nothing to do.
const backfill = async () => {
    const rows = await Complaint.findAll({ where: { isAnonymous: true, anonymousAlias: null }, attributes: ['id', 'isAnonymous', 'anonymousAlias'], order: [['id', 'ASC']] });
    if (!rows.length) return 0;
    const used = new Set((await Complaint.findAll({ where: { anonymousAlias: { [Op.ne]: null } }, attributes: ['anonymousAlias'], raw: true })).map((r) => r.anonymousAlias));
    for (const row of rows) await assign(row, used);
    console.log(`[anonymous] ${rows.length} anonymous feedback items were given an animal name.`);
    return rows.length;
};

// What the staff get to read of an anonymous feedback: the filer (and their follow-up replies) shown as the animal, nothing else of them.
const redact = (complaintJSON) => {
    if (!complaintJSON || !complaintJSON.isAnonymous) return complaintJSON;
    const alias = complaintJSON.anonymousAlias || null;
    const photo = alias ? `/animals/${slug(alias)}.svg` : null;
    const hide = (user) => {
        user.firstname = 'Anonymous';
        user.lastname = alias || 'Citizen';
        user.username = null;
        user.phoneNo = null;
        user.avatar = photo;
    };
    if (complaintJSON.complaintDetail && complaintJSON.complaintDetail.user) hide(complaintJSON.complaintDetail.user);
    if (Array.isArray(complaintJSON.responses)) {
        for (const response of complaintJSON.responses) if (response.user && response.user.role === 'citizen') hide(response.user);
    }
    return complaintJSON;
};

module.exports = { ANIMALS, slug, assign, backfill, redact };
