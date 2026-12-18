// The folder of the staff profile pictures (served at /uploads). Written the same way as in controllers/UserController.js, so the
// bundler resolves it to the very same folder the running server uses.
const path = require('path');
module.exports = path.join(__dirname, '../public/uploads');
