// models/complaintFile.js
'use strict';
const { Model } = require('sequelize');

module.exports = (sequelize, DataTypes) => { // <--- THIS IS THE REQUIRED FUNCTION EXPORT
  class ComplaintFile extends Model {
    static associate(models) {
      ComplaintFile.belongsTo(models.Complaint, {
        foreignKey: 'complaintId',
        as: 'complaint'
      });
    }
  }
  ComplaintFile.init({
    id: {
      allowNull: false,
      autoIncrement: true,
      primaryKey: true,
      type: DataTypes.INTEGER
    },
    complaintId: {
      type: DataTypes.INTEGER,
      allowNull: false,
      references: {
        model: 'Complaints',
        key: 'id'
      },
      onUpdate: 'CASCADE',
      onDelete: 'CASCADE'
    },
    filename: {
      type: DataTypes.STRING,
      allowNull: false
    },
    file: {
      // The key of the photo's file in the private storage folder (e.g. "complaints/2026/12/<random>.jpg", see utils/fileStore.js);
      // the API turns it into a signed link when it shows the feedback. Rows saved the old way hold a "data:image/jpeg;base64,..."
      // text instead, and are moved to files when the server starts (utils/legacyFileMigration.js).
      type: DataTypes.TEXT('long'),
      allowNull: false
    },
  }, {
    sequelize,
    modelName: 'ComplaintFile',
    tableName: 'complaintfiles',
    timestamps: true,
  });
  return ComplaintFile;
};