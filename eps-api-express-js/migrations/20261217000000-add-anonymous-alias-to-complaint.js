'use strict';

// The animal an anonymous feedback is shown under to the staff ("Anonymous Elephant"). Each name is used for one feedback only (the
// unique index), so two anonymous feedback items are never confused, and the same citizen's different feedback items cannot be
// told apart as coming from one person. Safe to run again.
/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    const sequelize = queryInterface.sequelize;
    const [columns] = await sequelize.query("SHOW COLUMNS FROM `complaints` LIKE 'anonymousAlias'");
    if (!columns.length) {
      await queryInterface.addColumn('complaints', 'anonymousAlias', { type: Sequelize.STRING(40), allowNull: true });
    }
    const [index] = await sequelize.query("SHOW INDEX FROM `complaints` WHERE Key_name = 'complaints_anonymous_alias_unique'");
    if (!index.length) {
      await queryInterface.addIndex('complaints', ['anonymousAlias'], { unique: true, name: 'complaints_anonymous_alias_unique' });
    }
  },

  async down(queryInterface) {
    const [index] = await queryInterface.sequelize.query("SHOW INDEX FROM `complaints` WHERE Key_name = 'complaints_anonymous_alias_unique'");
    if (index.length) await queryInterface.removeIndex('complaints', 'complaints_anonymous_alias_unique');
    await queryInterface.removeColumn('complaints', 'anonymousAlias');
  },
};
