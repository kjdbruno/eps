// The page and page size a list was asked for. The size comes from the address, so it is capped: `?limit=1000000` would otherwise
// read and send the whole table in one answer (and hold the server for as long as that takes).
exports.readPaging = (req, { defaultLimit = 10, maxLimit = 100 } = {}) => {
    const page = Math.min(Math.max(parseInt(req.query.page, 10) || 1, 1), 100000);
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || defaultLimit, 1), maxLimit);
    return { page, limit, offset: (page - 1) * limit };
};
