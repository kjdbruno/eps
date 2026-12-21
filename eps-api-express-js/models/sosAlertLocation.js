'use strict';
const { Model } = require('sequelize');

module.exports = (sequelize, DataTypes) => {
  class SosAlertLocation extends Model {
    static associate(models) {
      SosAlertLocation.belongsTo(models.SosAlert, { foreignKey: 'sosAlertId', as: 'alert', onDelete: 'CASCADE' });
    }
  }
  SosAlertLocation.init({
    sosAlertId: { type: DataTypes.INTEGER, allowNull: false },
    latitude: { type: DataTypes.DOUBLE, allowNull: true },
    longitude: { type: DataTypes.DOUBLE, allowNull: true },
    accuracy: { type: DataTypes.DOUBLE, allowNull: true },
  }, {
    sequelize,
    modelName: 'SosAlertLocation',
    tableName: 'sosalertlocations',
    timestamps: true,
  });
  return SosAlertLocation;
};
