'use strict';

// "Continue with Google" in the mobile app: the Google account's stable id (the token's `sub`), kept on the
// citizen it signs in as. Unique, so one Google account can only ever be one citizen. Idempotent, like the
// other recent migrations (the live server has no migration runner: see the deploy notes).
module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('Citizens');
    if (!table.googleSub) {
      await queryInterface.addColumn('Citizens', 'googleSub', { type: Sequelize.STRING(64), allowNull: true });
    }
    const indexes = await queryInterface.showIndex('Citizens');
    if (!indexes.some((i) => i.name === 'citizens_google_sub_unique')) {
      await queryInterface.addIndex('Citizens', ['googleSub'], { name: 'citizens_google_sub_unique', unique: true });
    }
  },

  async down(queryInterface) {
    const indexes = await queryInterface.showIndex('Citizens');
    if (indexes.some((i) => i.name === 'citizens_google_sub_unique')) {
      await queryInterface.removeIndex('Citizens', 'citizens_google_sub_unique');
    }
    const table = await queryInterface.describeTable('Citizens');
    if (table.googleSub) await queryInterface.removeColumn('Citizens', 'googleSub');
  },
};
