const express = require('express');

const { validateApiKey } = require('../middlewares/AuthMiddleware');
const { kioskLimiter } = require('../middlewares/rateLimiter');
const featureGate = require('../middlewares/featureGate');

module.exports = (KioskRatingController) => {

    const router = express.Router();

    router.use(featureGate.readOnly('csm'));

    router.post('/kiosk', validateApiKey, kioskLimiter, KioskRatingController.createKioskRating);

    return router;

};
