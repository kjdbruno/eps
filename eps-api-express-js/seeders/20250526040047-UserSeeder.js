'use strict';
const bcrypt = require('bcrypt');

// The two accounts the system starts with. Both are super: a super account is never asked to change its password
// (User model, AuthMiddleware), so the password below is the one they sign in with. It is written in this file:
// change it from the profile once the system is live.
//   SuperAdministrator  CICTO CSFLU   (the starter account; its password is not the username)
//   Administrator       System Administrator, office CICTO (IT), password Administrator
// Run again, it adds only what is missing.
const ACCOUNTS = [
  { firstname: 'CICTO', lastname: 'CSFLU', username: 'SuperAdministrator', password: 'ITdepSFC!TY98' },
  { firstname: 'System', lastname: 'Administrator', username: 'Administrator', password: 'Administrator' },
];

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up (queryInterface, Sequelize) {
    // the accounts belong to CICTO (needs the offices first: OfficeSeeder)
    const officeId = await queryInterface.rawSelect('Offices', { where: { alias: 'CICTO' } }, ['id']);
    if (!officeId) console.log('UserSeeder: the CICTO office does not exist yet, so the accounts are not linked to it. Run the OfficeSeeder first.');

    for (const a of ACCOUNTS) {
      let userId = await queryInterface.rawSelect('Users', { where: { username: a.username } }, ['id']);
      if (userId) { console.log(`UserSeeder: ${a.username} already exists, left as it is.`); continue; }
      await queryInterface.bulkInsert('Users', [{
        firstname: a.firstname,
        lastname: a.lastname,
        username: a.username,
        password: await bcrypt.hash(a.password, 10),
        role: 'super',
        avatar: '/uploads/avatar.png',
        isActive: true,
        mustChangePassword: false,
        createdAt: new Date(),
        updatedAt: new Date()
      }]);
      userId = await queryInterface.rawSelect('Users', { where: { username: a.username } }, ['id']);
      if (userId && officeId) {
        await queryInterface.bulkInsert('Staffs', [{ userId, officeId, createdAt: new Date(), updatedAt: new Date() }]);
      }
      console.log(`UserSeeder: ${a.username} created.`);
    }
  },

  async down (queryInterface, Sequelize) {
    for (const a of ACCOUNTS) {
      const userId = await queryInterface.rawSelect('Users', { where: { username: a.username } }, ['id']);
      if (userId) {
        await queryInterface.bulkDelete('Staffs', { userId });
        await queryInterface.bulkDelete('Users', { id: userId });
      }
    }
  }
};
