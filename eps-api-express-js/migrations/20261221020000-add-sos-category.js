'use strict';
// What kind of help an SOS asks for, so the dispatcher knows whom to send. Empty when the citizen did not say.
/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('sosalerts', 'category', { type: Sequelize.STRING(15), allowNull: true, after: 'status' });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('sosalerts', 'category');
  },
};
