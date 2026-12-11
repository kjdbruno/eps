'use strict';

// More indexes, for the screens that get slow first when the data grows (tens of thousands of feedback items, many staff online):
//   complaintoffices (officeId, complaintId)   an office's queue: "which complaints are with this office" is answered from the index alone
//   complaintoffices (isActive, receivedAt, receiveDeadline)   the "not acknowledged in time" queue and its counts
//   complaints (completedAt)                    the "still open past the deadline" queue
//   kioskratings (date)                         every CSM report filters by year, whatever the office
//   userlogs (socketId), (isOnline)             a socket that disconnects finds its row; the online list reads the online ones
//   notifications (receiverId, isRead, createdAt)   the bell: unread ones of one person, newest first, without sorting them afterwards
// Each is only added when it is not there yet, so this is safe to run again.
const INDEXES = [
  ['complaintoffices', 'complaintoffices_office_complaint_idx', ['officeId', 'complaintId']],
  ['complaintoffices', 'complaintoffices_overdue_idx', ['isActive', 'receivedAt', 'receiveDeadline']],
  ['complaints', 'complaints_completed_idx', ['completedAt']],
  ['kioskratings', 'kioskratings_date_idx', ['date']],
  ['userlogs', 'userlogs_socket_idx', ['socketId']],
  ['userlogs', 'userlogs_online_idx', ['isOnline']],
  ['notifications', 'notifications_receiver_read_created_idx', ['receiverId', 'isRead', 'createdAt']],
];

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface) {
    const sequelize = queryInterface.sequelize;
    for (const [table, name, columns] of INDEXES) {
      const [found] = await sequelize.query(`SHOW INDEX FROM \`${table}\` WHERE Key_name = '${name}'`);
      if (found.length) continue;
      // a column that already starts another index (a unique one, say) does not need a second index of its own
      if (columns.length === 1) {
        const [starts] = await sequelize.query(`SHOW INDEX FROM \`${table}\` WHERE Column_name = '${columns[0]}' AND Seq_in_index = 1`);
        if (starts.length) continue;
      }
      await queryInterface.addIndex(table, columns, { name });
    }
  },

  async down(queryInterface) {
    for (const [table, name] of INDEXES) {
      try { await queryInterface.removeIndex(table, name); } catch (e) { /* not there */ }
    }
  }
};
