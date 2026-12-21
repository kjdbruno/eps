'use strict';
const { Model } = require('sequelize');

// The signs a kind can be shown with: a name here, drawn as a Bootstrap icon by the staff app and a Material icon by the
// phone. A new one has to be added to both.
const ICONS = ['shield', 'fire', 'medical', 'rescue', 'car', 'water', 'power', 'child', 'people', 'animal', 'alert', 'other'];

module.exports = (sequelize, DataTypes) => {
  class SosCategory extends Model {}
  SosCategory.init({
    // what an alert stores; made from the label when the kind is added and never changed after
    code: { type: DataTypes.STRING(15), allowNull: false, unique: true },
    label: { type: DataTypes.STRING(30), allowNull: false },
    icon: { type: DataTypes.STRING(20), allowNull: false },
    color: { type: DataTypes.STRING(7), allowNull: false },
    sortOrder: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 0 },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
  }, {
    sequelize,
    modelName: 'SosCategory',
    tableName: 'soscategories',
    timestamps: true,
  });
  SosCategory.ICONS = ICONS;
  return SosCategory;
};
