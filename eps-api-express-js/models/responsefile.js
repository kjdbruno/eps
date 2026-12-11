// models/responseFile.js
'use strict';
const { Model } = require('sequelize');

module.exports = (sequelize, DataTypes) => { // <--- THIS IS THE REQUIRED FUNCTION EXPORT
  class ResponseFile extends Model {
    static associate(models) {
      ResponseFile.belongsTo(models.Response, {
        foreignKey: 'responseId',
        as: 'response'
      });
    }
  }
  ResponseFile.init({
    id: {
      allowNull: false,
      autoIncrement: true,
      primaryKey: true,
      type: DataTypes.INTEGER
    },
    responseId: {
      type: DataTypes.INTEGER,
      allowNull: false,
      references: {
        model: 'Responses',
        key: 'id'
      },
      onUpdate: 'CASCADE',
      onDelete: 'CASCADE'
    },
    filename: {
      type: DataTypes.STRING,
      allowNull: false
    },
    // The key of the file in the private storage folder (a photo, resized, or a PDF as it was sent): same as ComplaintFile.file.
    file: {
      type: DataTypes.TEXT('long'),
      allowNull: false
    },
  }, {
    sequelize,
    modelName: 'ResponseFile',
    tableName: 'responsefiles',
    timestamps: true,
  });
  return ResponseFile;
};