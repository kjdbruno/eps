const express = require('express');
const multer = require('multer');
const checkUploads = require('../middlewares/checkUploads');
const uploadFilter = require('../utils/uploadFilter');
const { verifyToken, softAuth, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const controller = require('../controllers/AnnouncementController');
const featureGate = require('../middlewares/featureGate');

const router = express.Router();
const picture = [
    multer({ storage: multer.memoryStorage(), limits: uploadFilter.limits(8 * 1024 * 1024, 1), fileFilter: uploadFilter.picturesOnly }).single('image'),
    checkUploads(),
];
const managers = [verifyToken, requireRole('super', 'admin')];

// Anyone may read what was published; a signed-in citizen also sees which ones they hearted, and the staff who manage
// them see the hidden ones too.
router.get('/', validateApiKey, softAuth, featureGate('announcement'), controller.list);
router.get('/:id', validateApiKey, softAuth, featureGate('announcement'), controller.get);
router.post('/:id/like', validateApiKey, verifyToken, requireRole('citizen'), featureGate('announcement'), controller.like);

// Writing them is the super admin's and the admin's.
router.post('/', ...managers, ...picture, controller.create);
router.post('/:id/update', ...managers, ...picture, controller.update);
router.post('/:id/enable', ...managers, controller.enable);
router.post('/:id/disable', ...managers, controller.disable);

module.exports = router;
