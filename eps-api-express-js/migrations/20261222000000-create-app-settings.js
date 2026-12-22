'use strict';
// Switches the Superadmin can turn on and off in Preference (today: the SOS module of the mobile app). A feature with no row
// is ON, so nothing changes until someone switches something.

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('appsettings', {
      key: { type: Sequelize.STRING(40), allowNull: false, primaryKey: true },
      value: { type: Sequelize.STRING(255), allowNull: false },
      updatedBy: { type: Sequelize.INTEGER, allowNull: true },
      createdAt: { allowNull: false, type: Sequelize.DATE },
      updatedAt: { allowNull: false, type: Sequelize.DATE },
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('appsettings');
  },
};
