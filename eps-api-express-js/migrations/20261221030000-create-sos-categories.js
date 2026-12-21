'use strict';
// The kinds of help an SOS can ask for, managed in Preference. sosalerts.category keeps the code, so an alert keeps its
// kind when the kind is renamed or switched off. The five that were built in are the starting list, with their old codes.
const STARTING = [
  { code: 'police', label: 'Police', icon: 'shield', color: '#2A78D6' },
  { code: 'fire', label: 'Fire', icon: 'fire', color: '#EB6834' },
  { code: 'medical', label: 'Medical', icon: 'medical', color: '#B3124B' },
  { code: 'disaster', label: 'Rescue', icon: 'rescue', color: '#1BA67A' },
  { code: 'other', label: 'Other', icon: 'other', color: '#7B57C2' },
];

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('soscategories', {
      id: { allowNull: false, autoIncrement: true, primaryKey: true, type: Sequelize.INTEGER },
      code: { type: Sequelize.STRING(15), allowNull: false, unique: true },
      label: { type: Sequelize.STRING(30), allowNull: false },
      icon: { type: Sequelize.STRING(20), allowNull: false },
      color: { type: Sequelize.STRING(7), allowNull: false },
      sortOrder: { type: Sequelize.INTEGER, allowNull: false, defaultValue: 0 },
      isActive: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      createdAt: { allowNull: false, type: Sequelize.DATE },
      updatedAt: { allowNull: false, type: Sequelize.DATE },
    });
    const now = new Date();
    await queryInterface.bulkInsert('soscategories',
      STARTING.map((kind, i) => ({ ...kind, sortOrder: (i + 1) * 10, isActive: true, createdAt: now, updatedAt: now })));
  },

  async down(queryInterface) {
    await queryInterface.dropTable('soscategories');
  },
};
