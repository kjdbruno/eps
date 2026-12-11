const fileStore = require('../utils/fileStore');

// After multer has the files in memory and before the controller creates anything: every file is looked at, so one bad file
// answers a clear 400 right away instead of failing half-way through (a feedback saved without its photos).
//   a picture must really decode as one (a renamed file or an SVG is refused); a PDF (only where allowed) must really be one.
module.exports = ({ pdf = false } = {}) => async (req, res, next) => {
    try {
        for (const file of req.files || (req.file ? [req.file] : [])) {
            if (pdf && file.mimetype === 'application/pdf') fileStore.checkPdf(file.buffer);
            else await fileStore.checkPicture(file.buffer);
        }
        next();
    } catch (error) {
        res.status(error.status || 400).json({ message: error.message });
    }
};
