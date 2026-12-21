const express = require('express');
const { verifyToken, requireRole } = require('../middlewares/AuthMiddleware');
const controller = require('../controllers/SosCategoryController');

const router = express.Router();
const managers = [verifyToken, requireRole('super', 'admin')];

router.get('/', ...managers, controller.list);
router.post('/', ...managers, controller.create);
router.post('/:id/update', ...managers, controller.update);
router.post('/:id/enable', ...managers, controller.enable);
router.post('/:id/disable', ...managers, controller.disable);

module.exports = router;
