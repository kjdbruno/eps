const express = require('express');
const router = express.Router();

const M = require('../controllers/MaintenanceController');
const { verifyToken, requireRole } = require('../middlewares/AuthMiddleware');

// Backing up is for super and admin; putting a backup back (it REPLACES all the data) is for super only.
router.get('/status', verifyToken, requireRole('super', 'admin'), M.status);
router.get('/history', verifyToken, requireRole('super', 'admin'), M.history);
router.post('/backup/ticket', verifyToken, requireRole('super', 'admin'), M.ticket);
router.get('/backup/download', M.download); // opened by the browser itself: it is authorised by the one-time ticket
router.get('/restore/progress', verifyToken, requireRole('super', 'admin'), M.progress);
router.post('/restore/upload', verifyToken, requireRole('super'), (req, res, next) => M.uploader(req, res, (err) => (err ? next(err) : next())), M.restoreUpload);
router.post('/restore/start', verifyToken, requireRole('super'), M.restoreStart);
router.delete('/restore/upload/:id', verifyToken, requireRole('super'), M.restoreDiscard);

module.exports = router;
