'use strict';
const { Model } = require('sequelize');

module.exports = (sequelize, DataTypes) => {
  class AnnouncementLike extends Model {
    static associate(models) {
      AnnouncementLike.belongsTo(models.Announcement, { foreignKey: 'announcementId', as: 'announcement', onDelete: 'CASCADE' });
    }
  }
  AnnouncementLike.init({
    id: { allowNull: false, autoIncrement: true, primaryKey: true, type: DataTypes.INTEGER },
    announcementId: { type: DataTypes.INTEGER, allowNull: false },
    userId: { type: DataTypes.INTEGER, allowNull: false },
  }, {
    sequelize,
    modelName: 'AnnouncementLike',
    tableName: 'announcementlikes',
    timestamps: true,
  });
  return AnnouncementLike;
};
