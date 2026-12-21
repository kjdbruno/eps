'use strict';
const { Model } = require('sequelize');

// what an announcement can be about (the API refuses anything else)
const CATEGORIES = ['news', 'advisory', 'event', 'program'];

module.exports = (sequelize, DataTypes) => {
  class Announcement extends Model {
    static associate(models) {
      Announcement.hasMany(models.AnnouncementLike, { foreignKey: 'announcementId', as: 'likes' });
    }
  }
  Announcement.init({
    id: { allowNull: false, autoIncrement: true, primaryKey: true, type: DataTypes.INTEGER },
    title: { type: DataTypes.STRING(150), allowNull: false },
    body: { type: DataTypes.TEXT, allowNull: false },
    category: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'news' },
    place: { type: DataTypes.STRING(120), allowNull: true },
    eventDate: { type: DataTypes.DATEONLY, allowNull: true },
    // a path under /uploads/announcements (public: an announcement is for everybody)
    image: { type: DataTypes.STRING, allowNull: true },
    // hidden ones are kept, but only the staff see them
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
    // when the citizens were told; an announcement is announced once, the first time it is published
    notifiedAt: { type: DataTypes.DATE, allowNull: true },
    createdBy: { type: DataTypes.INTEGER, allowNull: true },
  }, {
    sequelize,
    modelName: 'Announcement',
    tableName: 'announcements',
    timestamps: true,
  });
  Announcement.CATEGORIES = CATEGORIES;
  return Announcement;
};
