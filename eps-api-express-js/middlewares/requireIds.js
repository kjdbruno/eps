// Refuses a request with 400 when one of the named body fields is not a whole number above zero.
// Without this, a missing or odd value (empty body, "abc", an object) reached the database query and ended as a 500 error.
module.exports = (...fields) => (req, res, next) => {
    const body = req.body || {};
    for (const f of fields) {
        const v = body[f];
        if (!(typeof v === 'number' || (typeof v === 'string' && /^\d{1,12}$/.test(v))) || !(Number(v) > 0) || !Number.isInteger(Number(v))) {
            return res.status(400).json({ message: `"${f}" is required.` });
        }
    }
    next();
};
