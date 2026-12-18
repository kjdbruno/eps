'use strict';
const { Model } = require('sequelize');

// One row for every backup, restore and daily reminder (see utils/backup.js, utils/restore.js, utils/scheduler.js).
module.exports = (sequelize, DataTypes) => {
  class BackupLog extends Model {}
  BackupLog.init({
    id: { type: DataTypes.INTEGER, primaryKey: true, autoIncrement: true, allowNull: false },
    kind: { type: DataTypes.STRING(16), allowNull: false },
    status: { type: DataTypes.STRING(12), allowNull: false },
    userId: { type: DataTypes.INTEGER, allowNull: true },
    sizeBytes: { type: DataTypes.BIGINT, allowNull: true },
    tableCount: { type: DataTypes.INTEGER, allowNull: true },
    rowCount: { type: DataTypes.BIGINT, allowNull: true },
    fileCount: { type: DataTypes.INTEGER, allowNull: true },
    note: { type: DataTypes.TEXT, allowNull: true },
    finishedAt: { type: DataTypes.DATE, allowNull: true },
  }, { sequelize, modelName: 'BackupLog', tableName: 'backuplogs', timestamps: true });
  return BackupLog;
};
