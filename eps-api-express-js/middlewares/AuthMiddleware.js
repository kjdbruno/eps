const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { User } = require('../models');
const authCache = require('../utils/authCache');

// Tokens are signed and checked with HS256 only: a token that names another algorithm (or "none") is refused, whatever the library default.
const JWT_VERIFY = { algorithms: ['HS256'] };

// The account behind a token: id, role, whether it is active, when it was signed out, whether it must still choose a password.
// Kept for a few seconds (utils/authCache.js; the User model clears it on any change), so a busy server does not read it for every request.
const getAccount = async (id) => {
    const known = authCache.get(id);
    if (known) return known;
    const user = await User.findByPk(id, { attributes: ['id', 'role', 'isActive', 'forceLogoutAt', 'mustChangePassword'], raw: true });
    if (user) authCache.set(id, user);
    return user;
};
exports.getAccount = getAccount;
exports.JWT_VERIFY = JWT_VERIFY;

// the account may still use this token: it exists, is active and was not signed out after the token was issued
const sessionStillValid = (user, decoded) => {
    if (!user || !user.isActive) return false;
    if (user.forceLogoutAt && decoded.iat * 1000 < new Date(user.forceLogoutAt).getTime()) return false;
    return true;
};
exports.sessionStillValid = sessionStillValid;

// An account that has not yet chosen its own password (a seeded one: see User.mustChangePassword) may only choose it, sign
// out, or check its session: every other request is refused with 428 until it does.
const FIRST_LOGIN_ALLOWED = ['/api/change-password', '/api/logout', '/api/check-token'];

// An emergency dispatcher's account is for the SOS desk. Many routes here let any staff role in, or keep out only one of
// them, so this role is named the other way round: these paths (and what is under them) and nothing else.
const DISPATCHER_PATHS = [
    '/api/sos', '/api/messages', '/api/team/directory', '/api/notification', '/api/nav-badges',
    '/api/change-password', '/api/logout', '/api/check-token',
];
const pathOf = (req) => String(req.originalUrl).split('?')[0].replace(/\/+$/, '');
const dispatcherMay = (req) => {
    const path = pathOf(req).toLowerCase(); // routes are matched whatever the case
    return DISPATCHER_PATHS.some((allowed) => path === allowed || path.startsWith(`${allowed}/`));
};

exports.verifyToken = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    if (!authHeader) {
        return res.status(403).json({ error: 'No token provided' });
    }

    const token = authHeader.split(' ')[1]; // Assuming "Bearer TOKEN" format
    if (!token) {
        return res.status(403).json({ error: 'Token not properly formatted' });
    }

    jwt.verify(token, process.env.JWT_SECRET, JWT_VERIFY, async (err, decoded) => {
        if (err) {
            // Specific error messages for better debugging
            if (err.name === 'TokenExpiredError') {
                return res.status(401).json({ error: 'Token expired', message: 'Your session has expired. Please log in again.' });
            }
            if (err.name === 'JsonWebTokenError') {
                return res.status(401).json({ error: 'Failed to authenticate token', message: 'Invalid token. Please log in again.' });
            }
            return res.status(500).json({ error: 'Failed to authenticate token', message: 'An unexpected authentication error occurred.' });
        }

        // id/role are baked into the token at login and would otherwise stay stale for up to its
        // full 4h lifetime — re-reading both from the DB on every request means a disabled
        // account, or a role change (e.g. workstation promoted to admin, or demoted), takes effect
        // on the very next request instead of waiting for the old token to expire.
        try {
            const user = await getAccount(decoded.id);
            if (!user || !user.isActive) {
                return res.status(401).json({ error: 'Account disabled', message: 'This account is no longer active. Please log in again.' });
            }
            // decoded.iat is seconds since epoch (JWT standard); forceLogoutAt is a JS Date — any
            // token issued BEFORE this marker is rejected here, permanently (a fresh login issues
            // a new token with a newer iat, which passes again). Set by TWO call sites, both a
            // real logout, not just a live-app nicety: TeamController.forceLogout (an admin
            // kicking someone else, which also emits a live 'force_logout' socket event) and
            // AuthController.logout (self-service — otherwise a token stayed fully valid on the
            // server for the rest of its 4h lifetime regardless of the client deleting its own
            // copy). The message stays generic since either case can land here.
            if (user.forceLogoutAt && decoded.iat * 1000 < new Date(user.forceLogoutAt).getTime()) {
                return res.status(401).json({ error: 'Session invalidated', message: 'Your session has ended. Please log in again.' });
            }
            if (user.mustChangePassword && user.role !== 'super' && !FIRST_LOGIN_ALLOWED.includes(pathOf(req))) {
                return res.status(428).json({ error: 'Password change required', mustChangePassword: true, message: 'Please choose your own password first.' });
            }
            if (user.role === 'dispatcher' && !dispatcherMay(req)) {
                return res.status(403).json({ message: 'You do not have permission to perform this action.' });
            }
            req.userId = user.id;
            req.role = user.role;
            next();
        } catch (dbError) {
            console.error('verifyToken account check failed:', dbError);
            return res.status(500).json({ error: 'Failed to authenticate token', message: 'An unexpected authentication error occurred.' });
        }
    });
};

// Discussion comments and poll votes are open to guests AND citizens on the same endpoint — this
// decodes a JWT when one is present (so the request can be attributed to that account) but never
// rejects the request for having none. An invalid/expired token is treated the same as no token
// at all (just falls back to guest) rather than erroring, since being logged out shouldn't block
// someone from participating as a guest.
exports.softAuth = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    const token = authHeader ? authHeader.split(' ')[1] : null;
    if (!token) return next();

    jwt.verify(token, process.env.JWT_SECRET, JWT_VERIFY, async (err, decoded) => {
        if (!err && decoded) {
            // a disabled or signed-out account is a guest here too, not still itself
            try {
                const user = await getAccount(decoded.id);
                // on a public page a dispatcher is nobody in particular, outside the paths of that role
                if (sessionStillValid(user, decoded) && (user.role !== 'dispatcher' || dispatcherMay(req))) {
                    req.userId = user.id;
                    req.role = user.role;
                }
            } catch (e) { /* treated as a guest */ }
        }
        next();
    });
};

// Applied after verifyToken (needs req.role already decoded). Rejects with 403 when the
// authenticated user's role isn't one of the allowed ones for this route.
exports.requireRole = (...roles) => (req, res, next) => {
    if (!roles.includes(req.role)) {
        return res.status(403).json({ message: 'You do not have permission to perform this action.' });
    }
    next();
};

exports.validateApiKey = (req, res, next) => {
    const apiKey = req.headers['api'];
    if (!apiKey) {
        return res.status(403).json({ error: 'API key is missing' });
    }
    const key = String(apiKey).replace(/^"(.*)"$/, '$1');
    // compared in constant time, so the time it takes says nothing about how much of a guess was right
    const a = Buffer.from(key), b = Buffer.from(String(process.env.API_KEY || ''));
    if (!b.length || a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
        return res.status(401).json({ error: 'Invalid API key' });
    }
    next();
};