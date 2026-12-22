const express = require('express');
const { body, validationResult } = require('express-validator');
const { verifyToken, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const { isEnabled } = require('../utils/appFeatures');
const { sosRaiseLimiter, sosLocationLimiter, sosCategoryLimiter } = require('../middlewares/rateLimiter');

// Superadmin can switch SOS off for the mobile app (Preference > Features): a NEW alert is refused then. An alert already open
// is still answered, cancelled and followed (its other routes stay as they are).
const sosOn = async (req, res, next) => {
    if (await isEnabled('sos')) return next();
    res.status(503).json({ message: 'SOS is turned off for now. In an emergency call 911.', code: 'sos_disabled' });
};

const check = (req, res, next) => {
    const errors = validationResult(req);
    if (!errors.isEmpty()) return res.status(400).json({ errors: errors.array(), message: errors.array()[0].msg });
    next();
};

// A position is two numbers or nothing: an SOS goes through without one, a position update does not.
const place = (required) => [
    body('latitude').custom((value, { req }) => {
        const has = (v) => v !== undefined && v !== null && v !== '';
        if (!has(value) && !has(req.body.longitude)) {
            if (required) throw new Error('A position is required.');
            return true;
        }
        const lat = Number(value), lng = Number(req.body.longitude);
        if (!has(value) || !has(req.body.longitude) || !Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
            throw new Error('That position is not valid.');
        }
        return true;
    }),
    body('accuracy').optional({ values: 'null' }).isFloat({ min: 0, max: 100000 }).withMessage('That accuracy is not valid.'),
    check,
];

const citizen = [validateApiKey, verifyToken, requireRole('citizen')];
const viewers = [verifyToken, requireRole('super', 'admin', 'dispatcher', 'monitoring')];
const responders = [verifyToken, requireRole('super', 'admin', 'dispatcher')];
const anyone = [validateApiKey, verifyToken, requireRole('citizen', 'super', 'admin', 'dispatcher', 'monitoring')];

module.exports = (SosController) => {
    const router = express.Router();

    router.get('/categories', ...anyone, SosController.categories); // before '/:id'

    // the citizen's side
    router.post('/', ...citizen, sosOn, sosRaiseLimiter, ...place(false), SosController.create);
    router.get('/mine', ...citizen, SosController.mine);
    router.get('/history', ...citizen, SosController.history); // before '/:id', which is for staff
    router.post('/:id/category', ...citizen, sosCategoryLimiter, SosController.category);
    router.post('/:id/location', ...citizen, sosLocationLimiter, ...place(true), SosController.location);
    router.post('/:id/cancel', ...citizen, SosController.cancel);

    // the dispatcher's side
    router.get('/', ...viewers, SosController.list);
    router.get('/analytics', ...viewers, SosController.analytics);
    router.get('/:id', ...viewers, SosController.detail);
    router.post('/:id/acknowledge', ...responders, SosController.acknowledge);
    router.post('/:id/resolve', ...responders,
        body('note').optional({ values: 'null' }).isString().trim().isLength({ max: 500 }).withMessage('Keep the note under 500 characters.'),
        check, SosController.resolve);

    return router;
};
