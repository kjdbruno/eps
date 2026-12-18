'use strict';

// Two small tables for the maintenance work (the live server has no migration runner, so this is idempotent: see the deploy notes).
//   backuplogs  one row for every backup, restore and daily reminder: who, when, how big, did it work. It is NOT part of a backup
//               (restoring an old backup must not erase the history of the restores).
//   mailjobs    the outbox: an email is saved here at once and sent in the background (utils/mailQueue.js), so the request that
//               caused it does not wait for the mail server and a failed one is tried again. Not part of a backup either.
module.exports = {
  async up(queryInterface, Sequelize) {
    const tables = (await queryInterface.showAllTables()).map((t) => String(t.tableName || t).toLowerCase());

    if (!tables.includes('backuplogs')) {
      await queryInterface.createTable('backuplogs', {
        id: { type: Sequelize.INTEGER, autoIncrement: true, primaryKey: true, allowNull: false },
        kind: { type: Sequelize.STRING(16), allowNull: false },          // backup | restore | reminder
        status: { type: Sequelize.STRING(12), allowNull: false },        // running | ok | failed
        userId: { type: Sequelize.INTEGER, allowNull: true },
        sizeBytes: { type: Sequelize.BIGINT, allowNull: true },
        tableCount: { type: Sequelize.INTEGER, allowNull: true },
        rowCount: { type: Sequelize.BIGINT, allowNull: true },
        fileCount: { type: Sequelize.INTEGER, allowNull: true },
        note: { type: Sequelize.TEXT, allowNull: true },
        finishedAt: { type: Sequelize.DATE, allowNull: true },
        createdAt: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
        updatedAt: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      });
      await queryInterface.addIndex('backuplogs', ['kind', 'status', 'createdAt'], { name: 'backuplogs_kind_status_created_idx' });
    }

    if (!tables.includes('mailjobs')) {
      await queryInterface.createTable('mailjobs', {
        id: { type: Sequelize.INTEGER, autoIncrement: true, primaryKey: true, allowNull: false },
        kind: { type: Sequelize.STRING(40), allowNull: true },
        toAddress: { type: Sequelize.STRING(255), allowNull: false },
        fromAddress: { type: Sequelize.STRING(255), allowNull: true },
        subject: { type: Sequelize.STRING(255), allowNull: false },
        html: { type: Sequelize.TEXT('long'), allowNull: true },
        text: { type: Sequelize.TEXT, allowNull: true },
        status: { type: Sequelize.STRING(12), allowNull: false, defaultValue: 'pending' }, // pending | sending | sent | failed
        attempts: { type: Sequelize.INTEGER, allowNull: false, defaultValue: 0 },
        nextAttemptAt: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
        lastError: { type: Sequelize.STRING(500), allowNull: true },
        sentAt: { type: Sequelize.DATE, allowNull: true },
        createdAt: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
        updatedAt: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      });
      await queryInterface.addIndex('mailjobs', ['status', 'nextAttemptAt'], { name: 'mailjobs_status_next_idx' });
    }
  },

  async down(queryInterface) {
    await queryInterface.dropTable('mailjobs');
    await queryInterface.dropTable('backuplogs');
  },
};
