'use strict';
const { Model } = require('sequelize');

// The outbox: an email waiting to be sent, being sent, sent or given up (see utils/mailQueue.js).
module.exports = (sequelize, DataTypes) => {
  class MailJob extends Model {}
  MailJob.init({
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true, allowNull: false },
    kind: { type: DataTypes.STRING(40), allowNull: true },
    toAddress: { type: DataTypes.STRING(255), allowNull: false },
    fromAddress: { type: DataTypes.STRING(255), allowNull: true },
    subject: { type: DataTypes.STRING(255), allowNull: false },
    html: { type: DataTypes.TEXT('long'), allowNull: true },
    text: { type: DataTypes.TEXT, allowNull: true },
    status: { type: DataTypes.STRING(12), allowNull: false, defaultValue: 'pending' },
    attempts: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 0 },
    nextAttemptAt: { type: DataTypes.DATE, allowNull: false, defaultValue: DataTypes.NOW },
    lastError: { type: DataTypes.STRING(500), allowNull: true },
    sentAt: { type: DataTypes.DATE, allowNull: true },
  }, { sequelize, modelName: 'MailJob', tableName: 'mailjobs', timestamps: true });
  return MailJob;
};
