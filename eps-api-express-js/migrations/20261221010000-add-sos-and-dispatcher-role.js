'use strict';
// SOS alerts from citizens (with the places the phone has been while an alert is open) and the role that answers them.
/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.changeColumn('users', 'role', {
      type: Sequelize.ENUM('super', 'admin', 'workstation', 'citizen', 'monitoring', 'dispatcher'),
      allowNull: false,
    });

    const id = { allowNull: false, autoIncrement: true, primaryKey: true, type: Sequelize.INTEGER };
    const stamps = {
      createdAt: { allowNull: false, type: Sequelize.DATE },
      updatedAt: { allowNull: false, type: Sequelize.DATE },
    };
    const userRef = (allowNull, onDelete) => ({
      type: Sequelize.INTEGER, allowNull, references: { model: 'users', key: 'id' }, onUpdate: 'CASCADE', onDelete,
    });
    const place = {
      latitude: { type: Sequelize.DOUBLE, allowNull: true },
      longitude: { type: Sequelize.DOUBLE, allowNull: true },
      accuracy: { type: Sequelize.DOUBLE, allowNull: true },
    };

    await queryInterface.createTable('sosalerts', {
      id,
      userId: userRef(false, 'CASCADE'),
      status: { type: Sequelize.STRING(15), allowNull: false, defaultValue: 'open' },
      ...place,
      locatedAt: { type: Sequelize.DATE, allowNull: true },
      acknowledgedBy: userRef(true, 'SET NULL'),
      acknowledgedAt: { type: Sequelize.DATE, allowNull: true },
      closedBy: userRef(true, 'SET NULL'),
      closedAt: { type: Sequelize.DATE, allowNull: true },
      closeNote: { type: Sequelize.STRING(500), allowNull: true },
      ...stamps,
    });
    await queryInterface.addIndex('sosalerts', ['status', 'createdAt'], { name: 'sosalerts_status' });
    await queryInterface.addIndex('sosalerts', ['userId', 'status'], { name: 'sosalerts_user' });

    await queryInterface.createTable('sosalertlocations', {
      id,
      sosAlertId: {
        type: Sequelize.INTEGER, allowNull: false, references: { model: 'sosalerts', key: 'id' },
        onUpdate: 'CASCADE', onDelete: 'CASCADE',
      },
      ...place,
      ...stamps,
    });
    await queryInterface.addIndex('sosalertlocations', ['sosAlertId', 'createdAt'], { name: 'sosalertlocations_alert' });
  },

  // does not reassign accounts that already are dispatchers (the ENUM change fails while one exists)
  async down(queryInterface, Sequelize) {
    await queryInterface.dropTable('sosalertlocations');
    await queryInterface.dropTable('sosalerts');
    await queryInterface.changeColumn('users', 'role', {
      type: Sequelize.ENUM('super', 'admin', 'workstation', 'citizen', 'monitoring'),
      allowNull: false,
    });
  },
};
