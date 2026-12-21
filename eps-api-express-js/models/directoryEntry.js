'use strict';
const { Model } = require('sequelize');

const CATEGORIES = ['emergency', 'police', 'fire', 'medical', 'disaster', 'utilities', 'office'];

module.exports = (sequelize, DataTypes) => {
  class DirectoryEntry extends Model {
    static associate() {
      // No associations: a flat list of who to call.
    }
  }
  DirectoryEntry.init({
    id: { allowNull: false, autoIncrement: true, primaryKey: true, type: DataTypes.INTEGER },
    name: { type: DataTypes.STRING(120), allowNull: false },
    category: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'emergency' },
    // one or more numbers, separated by "/"
    numbers: { type: DataTypes.STRING(200), allowNull: false },
    description: { type: DataTypes.STRING(255), allowNull: true },
    address: { type: DataTypes.STRING(200), allowNull: true },
    sortOrder: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 0 },
    // hidden entries are not shown to citizens (a number that has not been checked stays hidden)
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
  }, {
    sequelize,
    modelName: 'DirectoryEntry',
    tableName: 'directoryentries',
    timestamps: true,
  });
  DirectoryEntry.CATEGORIES = CATEGORIES;
  return DirectoryEntry;
};
