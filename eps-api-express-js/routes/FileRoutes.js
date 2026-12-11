const express = require('express');
const fs = require('fs');
const router = express.Router();

const { ComplaintFile, ResponseFile } = require('../models');
const { getAccount } = require('../middlewares/AuthMiddleware');
const fileStore = require('../utils/fileStore');

// Opens one evidence file. There is no login header here, because a browser cannot send one for an <img>; the proof is the signed,
// expiring link the API put in the feedback it showed to somebody allowed to see it (utils/fileStore.js). A link that is wrong,
// changed, expired, or made for an account that has since been disabled is the same plain 404, so nothing is learned from it.
router.get('/:kind/:id', async (req, res) => {
    const gone = () => res.status(404).json({ message: 'Not found.' });
    try {
        const kind = req.params.kind;
        const id = parseInt(req.params.id, 10);
        const userId = parseInt(req.query.u, 10) || 0;
        const expires = parseInt(req.query.e, 10);
        if (!fileStore.linkIsValid(kind, id, userId, expires, req.query.s)) return gone();
        if (userId) {
            const account = await getAccount(userId);
            if (!account || !account.isActive) return gone();
        }

        const row = await (kind === 'c' ? ComplaintFile : ResponseFile).findByPk(id, { attributes: ['id', 'file', 'filename'], raw: true });
        const full = row && fileStore.absolutePath(row.file);
        if (!full) return gone();
        const stat = await fs.promises.stat(full).catch(() => null);
        if (!stat) return gone();

        const ext = row.file.split('.').pop();
        const name = (String(row.filename || '').replace(/[^\w. -]/g, '').replace(/\.[^.]*$/, '').slice(0, 80) || 'evidence') + '.' + ext;
        res.set({
            'Content-Type': fileStore.typeOf(row.file),
            'Content-Length': stat.size,
            'Content-Disposition': `inline; filename="${name}"`,
            'X-Content-Type-Options': 'nosniff',
            'Cache-Control': 'private, max-age=3600',
        });
        fs.createReadStream(full).on('error', () => res.destroy()).pipe(res);
    } catch (error) {
        console.error('Error opening an evidence file:', error);
        res.status(500).json({ message: 'Something went wrong on the server. Please try again.' });
    }
});

module.exports = router;
