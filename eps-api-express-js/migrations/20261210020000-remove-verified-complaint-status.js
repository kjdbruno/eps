'use strict';
/** @type {import('sequelize-cli').Migration} */
// A feedback is verified by the account that filed it, so "verified" is not a status: it starts Pending. Feedback still carrying the
// old value goes to Unassigned when no office holds it yet, otherwise to Pending, and the value is dropped from the status column.
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.sequelize.query(`
      UPDATE complaints SET status = 'unassigned'
      WHERE status = 'verified'
        AND id NOT IN (SELECT DISTINCT complaintId FROM complaintoffices WHERE isActive = true)
    `);
    await queryInterface.sequelize.query(`UPDATE complaints SET status = 'pending' WHERE status = 'verified'`);
    await queryInterface.changeColumn('complaints', 'status', {
      type: Sequelize.ENUM('pending', 'unassigned', 'ongoing', 'completed', 'cancelled')
    });
  },

  async down(queryInterface, Sequelize) {
    await queryInterface.changeColumn('complaints', 'status', {
      type: Sequelize.ENUM('verified', 'pending', 'unassigned', 'ongoing', 'completed', 'cancelled')
    });
  }
};
