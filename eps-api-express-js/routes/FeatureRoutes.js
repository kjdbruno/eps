const express = require('express');
const { verifyToken, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const controller = require('../controllers/FeatureController');

// GET /api/features: for the apps, with the API key (no sign-in: the app asks before anyone signs in)
const open = express.Router();
open.get('/', validateApiKey, controller.publicFlags);

// /api/preference/features: the Superadmin's page, and nobody else
const manage = express.Router();
const superOnly = [verifyToken, requireRole('super')];
manage.get('/', ...superOnly, controller.list);
manage.post('/:key/enable', ...superOnly, controller.enable);
manage.post('/:key/disable', ...superOnly, controller.disable);

module.exports = { open, manage };
