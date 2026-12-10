'use strict';
/** @type {import('sequelize-cli').Migration} */
// Filing needs a verified account, so a feedback is never "unverified" any more. A guest filing that was never confirmed (the
// old email-code flow) never entered the process: it is closed as cancelled, then the status is dropped from the column.
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.sequelize.query(`UPDATE complaints SET status = 'cancelled' WHERE status = 'unverified'`);
    await queryInterface.changeColumn('complaints', 'status', {
      type: Sequelize.ENUM('verified', 'pending', 'unassigned', 'ongoing', 'completed', 'cancelled')
    });
  },

  async down(queryInterface, Sequelize) {
    // the cancelled rows stay cancelled; only the value is allowed again
    await queryInterface.changeColumn('complaints', 'status', {
      type: Sequelize.ENUM('unverified', 'verified', 'pending', 'unassigned', 'ongoing', 'completed', 'cancelled')
    });
  }
};
