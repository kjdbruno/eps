const { Sequelize } = require('sequelize');
const jwt = require('jsonwebtoken'); // Need jwt for socket auth
const { User, Staff, UserLog, Office, Notification } = require("../models");
const { getAccount, sessionStillValid, JWT_VERIFY } = require('../middlewares/AuthMiddleware');
const { addUserSocket, removeSocket, getUserSocketIds } = require('../utils/connectedUsers');

const onlineUsers = {};

// Store mapping from socket.id to its expiration timer
const socketExpirationTimers = new Map();

// jwt.verify only proves the token's SIGNATURE and EXPIRY are still valid — it says nothing about
// whether the account has since been disabled or force-logged-out (a super admin disabling the
// account, or a self-service logout — see AuthController.logout/UserController.disableUser). Those
// are revoked application-side (User.isActive/forceLogoutAt), which is exactly what
// AuthMiddleware.verifyToken already re-checks on every HTTP request — but 'authenticate'/
// 'register' below never did, so a device that was already kicked could still reconnect its
// socket later (browser reopened, network restored, laptop woken up) using its old, cryptographically-
// still-valid-looking token, get marked online again, and keep receiving live pushes — a "past
// session" slipping back in rather than staying logged out. Shared here so both handlers enforce
// the exact same rule verifyToken does.
const isAccountStillValid = async (decoded) => {
    try {
        return sessionStillValid(await getAccount(decoded.id), decoded);
    } catch (e) {
        return false;
    }
};

// Only these roles are staff: they are the ones that see who is online (the 'loadLogs' list). A citizen's socket joins no room.
const STAFF_ROLES = ['super', 'admin', 'workstation', 'monitoring', 'dispatcher'];
// and these are told when an SOS alert changes (only its number: see controllers/SosController.js)
const SOS_ROLES = ['super', 'admin', 'monitoring', 'dispatcher'];

const joinRooms = (socket, role) => {
    if (STAFF_ROLES.includes(role)) socket.join('staff');
    if (SOS_ROLES.includes(role)) socket.join('sos');
};

// Printing every connection and timer to the console costs time on a busy server and fills the logs; SOCKET_DEBUG=true turns it back on.
const debug = process.env.SOCKET_DEBUG === 'true' ? console.log.bind(console) : () => {};

module.exports = function (io) {

    io.on('connection', (socket) => {

        debug(`Socket ${socket.id} connected`);

        // Function to clear existing timer for a socket
        const clearSocketTimer = (socketId) => {
            if (socketExpirationTimers.has(socketId)) {
                clearTimeout(socketExpirationTimers.get(socketId));
                socketExpirationTimers.delete(socketId);
                debug(`Cleared expiration timer for socket ${socketId}`);
            }
        };

        // Event to authenticate the socket connection with a JWT
        socket.on('authenticate', (data) => {
            clearSocketTimer(socket.id); // Clear any previous timer if re-authenticating

            const token = data && data.token;
            if (!token || typeof token !== 'string') {
                socket.emit('auth_error', { message: 'No token provided' });
                socket.emit('force_logout', { reason: 'no_token_provided' }); // Force logout if no token
                return;
            }

            jwt.verify(token, process.env.JWT_SECRET, JWT_VERIFY, async (err, decoded) => {
                if (err) {
                    console.error('Socket authentication failed for', socket.id, ':', err.message);
                    socket.emit('auth_error', { message: 'Invalid or expired token', error: err.name });
                    socket.emit('force_logout', { reason: 'invalid_token' }); // Force logout if invalid/expired
                    return;
                }

                if (!(await isAccountStillValid(decoded))) {
                    debug(`Socket ${socket.id} presented a revoked session for user ${decoded.id} — rejecting.`);
                    socket.emit('auth_error', { message: 'Session no longer valid' });
                    socket.emit('force_logout', { reason: 'session_revoked' });
                    return;
                }

                const userId = decoded.id;
                socket.userId = userId; // Attach userId to the socket
                socket.role = decoded.role;
                // the staff list of who is online goes only to signed-in staff, never to a stranger who merely connected
                joinRooms(socket, decoded.role);

                // Add socket to connected users
                addUserSocket(userId, socket.id);
                debug(`Socket ${socket.id} authenticated as user ${userId}. Total sockets for user ${userId}: ${getUserSocketIds(userId).length}`);

                // UserLog.isOnline/socketId used to only ever get CLEARED (see 'disconnect' below)
                // — nothing ever set them true on a successful connect, so emitLoggedUsers()'s
                // `WHERE isOnline = true` query always came back empty and 'loadLogs' never
                // actually reflected who was online. findOrCreate covers a user's very first
                // connection too, when no UserLog row exists for them yet.
                //
                // userId now has a real unique DB constraint (see the
                // add-unique-constraint-userlogs-userid migration — the column was only ever a
                // plain index before, so two near-simultaneous connects from the same user, e.g.
                // two browser tabs opening within the same tick, could each pass findOrCreate's
                // own SELECT before either INSERT landed and both create their own row; that's
                // exactly how one account ended up listed twice on the Team panel). With the
                // constraint in place a genuine race now surfaces as a
                // SequelizeUniqueConstraintError instead of a silent duplicate — caught here by
                // re-fetching the row the other connect just created and updating that one instead.
                try {
                    const [log] = await UserLog.findOrCreate({
                        where: { userId },
                        defaults: { isOnline: true, socketId: socket.id }
                    });
                    await log.update({ isOnline: true, socketId: socket.id });
                } catch (logError) {
                    if (logError.name === 'SequelizeUniqueConstraintError') {
                        try {
                            await UserLog.update({ isOnline: true, socketId: socket.id }, { where: { userId } });
                        } catch (retryError) {
                            console.error(`Failed to mark user ${userId} online (retry after race):`, retryError);
                        }
                    } else {
                        console.error(`Failed to mark user ${userId} online:`, logError);
                    }
                }

                socket.emit('authenticated', { userId: userId });

                //emit loggedUsers
                emitLoggedUsers();

                //fetch notification
                emitNotifications(userId);

                // Set a timer for token expiration
                const expiresInSeconds = decoded.exp - (Date.now() / 1000); // Calculate remaining time in seconds
                if (expiresInSeconds > 0) {
                    // setTimeout cannot wait longer than 2^31-1 ms (about 24.8 days): a longer delay (a 30-day "remember me" token) is
                    // silently turned into 1 ms, which signed the person out the moment their socket connected. So wait in
                    // steps of at most that long and check again until the token really has run out.
                    const MAX_WAIT_MS = 2147483647;
                    const arm = () => {
                        const remainingMs = (decoded.exp * 1000) - Date.now();
                        const timer = setTimeout(() => {
                            if ((decoded.exp * 1000) - Date.now() > 1000) return arm();
                            debug(`Socket ${socket.id} (user ${userId}) token expired. Forcing logout.`);
                            socket.emit('force_logout', { reason: 'token_expired' });
                        }, Math.max(1, Math.min(remainingMs, MAX_WAIT_MS)));
                        socketExpirationTimers.set(socket.id, timer);
                    };
                    arm();
                    debug(`Set expiration timer for socket ${socket.id} to ${expiresInSeconds} seconds.`);
                } else {
                    debug(`Token for socket ${socket.id} (user ${userId}) already expired on authentication.`);
                    socket.emit('force_logout', { reason: 'token_already_expired' });
                }
            });
        });

        //on register socket
        socket.on('register', async (data ) => {
            const token = data && data.token;
            if (!token || typeof token !== 'string') {
                socket.emit('auth_error', { message: 'No token provided' });
                socket.emit('force_logout', { reason: 'no_token_provided' }); // Force logout if no token
                return;
            }

            jwt.verify(token, process.env.JWT_SECRET, JWT_VERIFY, async (err, decoded) => {
                if (err) {
                    console.error('Socket authentication failed for', socket.id, ':', err.message);
                    socket.emit('auth_error', { message: 'Invalid or expired token', error: err.name });
                    socket.emit('force_logout', { reason: 'invalid_token' }); // Force logout if invalid/expired
                    return;
                }

                if (!(await isAccountStillValid(decoded))) {
                    debug(`Socket ${socket.id} presented a revoked session for user ${decoded.id} — rejecting.`);
                    socket.emit('auth_error', { message: 'Session no longer valid' });
                    socket.emit('force_logout', { reason: 'session_revoked' });
                    return;
                }

                const userId = decoded.id;
                debug(`Socket ${socket.id} registered for user ${userId}`);
                socket.userId = userId;
                socket.role = decoded.role;
                joinRooms(socket, decoded.role);

                //Emit logged users
                emitLoggedUsers();

                //emit notifications
                emitNotifications(userId);
            });
        });

        //disconnect socket
        socket.on('disconnect', async () => {

            debug(`Socket disconnected: ${socket.id}`);

            removeSocket(socket.id); // stop targeting this socket for future notification pushes
            clearSocketTimer(socket.id);

            try {
                const log = await UserLog.findOne({ where: { socketId: socket.id } });
                if (log) {
                    await log.update({ isOnline: false, socketId: null });
                    emitLoggedUsers();
                }
            } catch (error) {
                console.error(`Failed to mark socket ${socket.id} offline:`, error);
            }

            for (const [uid, sid] of Object.entries(onlineUsers)) {
              if (sid === socket.id) delete onlineUsers[uid];
            }

        });

        // Only the signed-in account's OWN notifications: the id used to come from the message itself, so any connected
        // socket could mark somebody else's notifications as read.
        socket.on('readNotification', async () => {
            if (!socket.userId) return;
            try {
                await Notification.update({ isRead: true }, { where: { receiverId: socket.userId } });
                emitNotifications(socket.userId);
            } catch (error) {
                console.error(`Failed to mark notifications read for user ${socket.userId}:`, error);
            }
        });

    });

    // Everybody who opens or closes a screen would make the server read the whole online list and send it to every staff screen:
    // with a morning rush of sign-ins that is hundreds of identical queries. The list is built at most once every 2 seconds,
    // and only goes to the signed-in staff room (never to an unauthenticated socket).
    let loggedUsersTimer = null;
    function emitLoggedUsers() {
        if (loggedUsersTimer) return;
        loggedUsersTimer = setTimeout(async () => {
            loggedUsersTimer = null;
            try {
                const users = await UserLog.findAll({
                    where: { isOnline: true },
                    include: {
                        model: User,
                        as: 'user',
                        attributes: { exclude: ['password', 'forceLogoutAt', 'mustChangePassword'] },
                        include: {
                            model: Staff,
                            as: 'staff',
                            include: { model: Office, as: 'office' }
                        }
                    }
                });
                io.to('staff').emit('loadLogs', users);
            } catch (error) {
                console.error('Failed to send the online list:', error);
            }
        }, 2000);
    }

    // Pushes ONLY to receiverId's own connected socket(s) — NOT a global io.emit(), which used to
    // hand every other connected staff member this same receiver's notification count/list on
    // every authenticate/register/readNotification (a real cross-user data leak: whoever happened
    // to be online would see their own badge overwritten by someone else's).
    async function emitNotifications(receiverId) {
        const notificationCount = await Notification.count({
            where: {
                receiverId: receiverId,
                isRead: false
            }
        });
        const notifications = await Notification.findAll({
            where: {
                isRead: false,
                receiverId
            },
            order: [
                ['createdAt', 'DESC'] // 'DESC' for latest first (descending order)
            ],
            limit: 100 // the bell shows the newest ones; the count above is the real total
        });

        getUserSocketIds(receiverId).forEach(socketId => {
            io.to(socketId).emit('loadNotifications', notificationCount, notifications);
        });
    }

}