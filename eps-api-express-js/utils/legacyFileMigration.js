// Moves the evidence that is still stored the old way (a "data:image/jpeg;base64,..." text inside the database row) into files, so the
// database stops carrying the pictures. It runs by itself, in the background, every time the server starts, and it is safe to run
// again: a row that already holds a file key is not touched, and when nothing is left it costs one quick query.
//
//   - a few rows at a time, with a pause between, so the screens stay quick while it works
//   - a row is only changed after its file is safely written; a row that cannot be read is left as it was and reported
//   - MIGRATE_FILES_ON_START=false turns it off
const { Op } = require('sequelize');
const { ComplaintFile, ResponseFile, sequelize } = require('../models');
const fileStore = require('./fileStore');

const BATCH = 5;
const pause = () => new Promise((resolve) => setTimeout(resolve, 50));

const convert = async (Model, folder) => {
    let moved = 0;
    let failed = 0;
    let lastId = 0;
    for (;;) {
        const rows = await Model.findAll({
            where: { id: { [Op.gt]: lastId }, file: { [Op.like]: 'data:%' } },
            attributes: ['id', 'file'],
            order: [['id', 'ASC']],
            limit: BATCH,
        });
        if (!rows.length) break;
        for (const row of rows) {
            lastId = row.id;
            try {
                const match = /^data:([^;]+);base64,([\s\S]+)$/.exec(row.file);
                if (!match) { failed++; continue; }
                const key = await fileStore.saveExisting(folder, Buffer.from(match[2], 'base64'), match[1]);
                await Model.update({ file: key }, { where: { id: row.id } });
                moved++;
            } catch (error) {
                failed++;
                console.error(`[files] ${Model.name} ${row.id} could not be moved: ${error.message}`);
            }
        }
        await pause();
    }
    return { moved, failed };
};

exports.run = async () => {
    if (process.env.MIGRATE_FILES_ON_START === 'false') return;
    const complaints = await convert(ComplaintFile, 'complaints');
    const responses = await convert(ResponseFile, 'responses');
    const moved = complaints.moved + responses.moved;
    const failed = complaints.failed + responses.failed;
    // the emptied rows still hold their space on disk until the tables are rebuilt
    if (moved) await sequelize.query('OPTIMIZE TABLE complaintfiles, responsefiles').catch((e) => console.error('[files] could not shrink the tables:', e.message));
    if (moved || failed) console.log(`[files] moved ${moved} evidence file(s) out of the database into ${fileStore.ROOT}${failed ? `; ${failed} could not be moved (see above)` : ''}.`);
};
