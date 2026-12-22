const express = require('express');
const { verifyToken, softAuth, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const controller = require('../controllers/DirectoryController');
const featureGate = require('../middlewares/featureGate');

const router = express.Router();
// switched off = read-only: the hotlines can still be read and called, the entries cannot be changed (except by the Superadmin)
router.use(featureGate.readOnly('directory'));
const managers = [verifyToken, requireRole('super', 'admin')];

// The hotlines are for everybody, signed in or not. The staff who manage them also get the hidden ones.
router.get('/', validateApiKey, softAuth, controller.list);
router.post('/', ...managers, controller.create);
router.post('/:id/update', ...managers, controller.update);
router.post('/:id/enable', ...managers, controller.enable);
router.post('/:id/disable', ...managers, controller.disable);

module.exports = router;
