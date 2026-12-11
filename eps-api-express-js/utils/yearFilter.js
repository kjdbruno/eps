const { Op } = require('sequelize');

// "date falls in this year", written as a range on the column. The old form, EXTRACT(YEAR FROM date) = 2026, wraps the column in a
// function, which stops MySQL from using the index on it: every report read the whole ratings table. A range reads only that year.
// Used inside a `where` as a plain condition, e.g. { [Op.and]: [inYear(2026)] }.
exports.inYear = (year, column = 'date') => {
    const y = parseInt(year, 10);
    if (!y || y < 1970 || y > 2200) return { id: -1 }; // not a year: matches nothing
    return { [column]: { [Op.gte]: new Date(Date.UTC(y, 0, 1)), [Op.lt]: new Date(Date.UTC(y + 1, 0, 1)) } };
};
