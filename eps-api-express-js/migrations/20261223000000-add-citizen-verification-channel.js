'use strict';

// How the citizen's verification code was sent: 'sms' or 'email'. After verifying it says what was proven: a code read from a text
// message proves the phone number, not the email address. null = accounts from before text messages, which used email.
// Idempotent, like the other recent migrations (the live server has no migration runner: see the deploy notes).
module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('Citizens');
    if (!table.verificationChannel) {
      await queryInterface.addColumn('Citizens', 'verificationChannel', { type: Sequelize.STRING(8), allowNull: true });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('Citizens');
    if (table.verificationChannel) await queryInterface.removeColumn('Citizens', 'verificationChannel');
  },
};
