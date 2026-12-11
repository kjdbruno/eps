const express = require('express');
const router = express.Router();

const { verifyToken } = require('../middlewares/AuthMiddleware');
const NavBadgeController = require('../controllers/NavBadgeController');

// 10 s of reuse per account; a "seen" POST by the same account clears it so the badge drops immediately
const badgeCache = require('../middlewares/userCache')(10);

router.get('/', verifyToken, badgeCache, NavBadgeController.getBadges);
router.post('/seen', verifyToken, badgeCache, NavBadgeController.markSeen);

module.exports = router;
