'use strict';
const { Model } = require('sequelize');

module.exports = (sequelize, DataTypes) => {
  class SosAlert extends Model {
    static associate(models) {
      SosAlert.belongsTo(models.User, { foreignKey: 'userId', as: 'citizenUser', onDelete: 'CASCADE' });
      SosAlert.belongsTo(models.User, { foreignKey: 'acknowledgedBy', as: 'acknowledger', onDelete: 'SET NULL' });
      SosAlert.belongsTo(models.User, { foreignKey: 'closedBy', as: 'closer', onDelete: 'SET NULL' });
      SosAlert.hasMany(models.SosAlertLocation, { foreignKey: 'sosAlertId', as: 'locations', onDelete: 'CASCADE' });
    }
  }
  SosAlert.init({
    userId: { type: DataTypes.INTEGER, allowNull: false },
    // open -> acknowledged -> resolved; the citizen may cancel while it is open or acknowledged
    status: { type: DataTypes.STRING(15), allowNull: false, defaultValue: 'open' },
    // what kind of help (soscategories.code), as the citizen chose it; empty when they did not say
    category: { type: DataTypes.STRING(15), allowNull: true },
    // where the phone was last: all three stay empty until it sends a position
    latitude: { type: DataTypes.DOUBLE, allowNull: true },
    longitude: { type: DataTypes.DOUBLE, allowNull: true },
    accuracy: { type: DataTypes.DOUBLE, allowNull: true },
    locatedAt: { type: DataTypes.DATE, allowNull: true },
    acknowledgedBy: { type: DataTypes.INTEGER, allowNull: true },
    acknowledgedAt: { type: DataTypes.DATE, allowNull: true },
    closedBy: { type: DataTypes.INTEGER, allowNull: true },
    closedAt: { type: DataTypes.DATE, allowNull: true },
    closeNote: { type: DataTypes.STRING(500), allowNull: true },
  }, {
    sequelize,
    modelName: 'SosAlert',
    tableName: 'sosalerts',
    timestamps: true,
  });
  return SosAlert;
};
