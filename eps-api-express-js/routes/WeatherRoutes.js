const express = require('express');
const { validateApiKey } = require('../middlewares/AuthMiddleware');
const weather = require('../utils/weather');

// GET /api/weather?lat=..&lon=..: the weather of a place, with any tropical cyclone and the wind signal expected there. For the
// apps, with the API key only (a citizen who has not signed in can look too). Without a position it is San Fernando City.
const router = express.Router();
const CITY = { lat: 16.6159, lon: 120.3209 };

router.get('/', validateApiKey, async (req, res) => {
    const has = req.query.lat !== undefined || req.query.lon !== undefined;
    const lat = has ? Number(req.query.lat) : CITY.lat;
    const lon = has ? Number(req.query.lon) : CITY.lon;
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180) {
        return res.status(400).json({ message: 'That position is not valid.' });
    }
    try {
        res.json({ data: await weather(lat, lon), city: !has });
    } catch (e) {
        console.error('Weather could not be had:', e.message);
        res.status(502).json({ message: 'The weather could not be loaded right now. Please try again in a moment.' });
    }
});

module.exports = router;
