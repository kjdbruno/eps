// One message to every citizen with a working account: the bell (a stored row and, for whoever is connected, the live
// socket) and a push to their phones. Meant to run after the request has been answered; it never throws.
const { Op } = require('sequelize');
const { User, Citizen, Notification } = require('../models');
const { getUserSocketIds } = require('./connectedUsers');
const { sendPushToMany } = require('./push');

const BATCH = 1000;

const notifyAllCitizens = async (io, { content, link }) => {
    try {
        const users = await User.findAll({
            where: { role: 'citizen', isActive: true },
            attributes: ['id'],
            include: { model: Citizen, as: 'citizen', attributes: [], where: { isVerified: true } },
            raw: true,
        });
        const ids = users.map((u) => u.id);

        for (let i = 0; i < ids.length; i += BATCH) {
            await Notification.bulkCreate(ids.slice(i, i + BATCH).map((receiverId) => ({ receiverId, content, link })));
        }

        // only whoever is connected right now needs the live list
        const connected = io ? ids.filter((id) => getUserSocketIds(id).length) : [];
        for (let i = 0; i < connected.length; i += BATCH) {
            const unread = await Notification.findAll({
                where: { receiverId: { [Op.in]: connected.slice(i, i + BATCH) }, isRead: false },
                order: [['createdAt', 'DESC'], ['id', 'DESC']],
            });
            const byUser = new Map();
            unread.forEach((n) => byUser.set(n.receiverId, [...(byUser.get(n.receiverId) || []), n]));
            byUser.forEach((list, userId) => {
                getUserSocketIds(userId).forEach((socketId) => io.to(socketId).emit('loadNotifications', list.length, list));
            });
        }

        await sendPushToMany(ids, { body: content, data: { link: link || '' } });
        return ids.length;
    } catch (error) {
        console.error('Failed to notify the citizens:', error.message);
        return 0;
    }
};

module.exports = { notifyAllCitizens };
