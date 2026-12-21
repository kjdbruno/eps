'use strict';
// Announcements (with their "hearts"), the directory of hotlines, and where a notification leads when it is tapped.
/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    const id = { allowNull: false, autoIncrement: true, primaryKey: true, type: Sequelize.INTEGER };
    const stamps = {
      createdAt: { allowNull: false, type: Sequelize.DATE },
      updatedAt: { allowNull: false, type: Sequelize.DATE },
    };
    const userRef = (allowNull, onDelete) => ({
      type: Sequelize.INTEGER, allowNull, references: { model: 'users', key: 'id' }, onUpdate: 'CASCADE', onDelete,
    });

    await queryInterface.createTable('announcements', {
      id,
      title: { type: Sequelize.STRING(150), allowNull: false },
      body: { type: Sequelize.TEXT, allowNull: false },
      category: { type: Sequelize.STRING(20), allowNull: false, defaultValue: 'news' },
      place: { type: Sequelize.STRING(120), allowNull: true },
      eventDate: { type: Sequelize.DATEONLY, allowNull: true },
      image: { type: Sequelize.STRING, allowNull: true },
      isActive: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      notifiedAt: { type: Sequelize.DATE, allowNull: true },
      createdBy: userRef(true, 'SET NULL'),
      ...stamps,
    });
    await queryInterface.addIndex('announcements', ['isActive', 'createdAt'], { name: 'announcements_shown' });

    await queryInterface.createTable('announcementlikes', {
      id,
      announcementId: {
        type: Sequelize.INTEGER, allowNull: false, references: { model: 'announcements', key: 'id' },
        onUpdate: 'CASCADE', onDelete: 'CASCADE',
      },
      userId: userRef(false, 'CASCADE'),
      ...stamps,
    });
    await queryInterface.addIndex('announcementlikes', ['announcementId', 'userId'], { unique: true, name: 'announcementlikes_once' });

    await queryInterface.createTable('directoryentries', {
      id,
      name: { type: Sequelize.STRING(120), allowNull: false },
      category: { type: Sequelize.STRING(20), allowNull: false, defaultValue: 'emergency' },
      numbers: { type: Sequelize.STRING(200), allowNull: false },
      description: { type: Sequelize.STRING(255), allowNull: true },
      address: { type: Sequelize.STRING(200), allowNull: true },
      sortOrder: { type: Sequelize.INTEGER, allowNull: false, defaultValue: 0 },
      isActive: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      ...stamps,
    });

    await queryInterface.addColumn('notifications', 'link', { type: Sequelize.STRING(60), allowNull: true });
  },
  async down(queryInterface) {
    await queryInterface.removeColumn('notifications', 'link');
    await queryInterface.dropTable('directoryentries');
    await queryInterface.dropTable('announcementlikes');
    await queryInterface.dropTable('announcements');
  },
};
