'use strict';
const { Model } = require('sequelize');

// One row per setting: key and value, and who last changed it. See utils/appFeatures.js.
module.exports = (sequelize, DataTypes) => {
  class AppSetting extends Model {}
  AppSetting.init({
    key: { type: DataTypes.STRING(40), allowNull: false, primaryKey: true },
    value: { type: DataTypes.STRING(255), allowNull: false },
    updatedBy: { type: DataTypes.INTEGER, allowNull: true },
  }, {
    sequelize,
    modelName: 'AppSetting',
    tableName: 'appsettings',
    timestamps: true,
  });
  return AppSetting;
};
