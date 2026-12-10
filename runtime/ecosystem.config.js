// pm2 file for the BUILD layout (what is on the server: api/ = the ncc bundle, web/* = the built apps, serve.js).
//   pm2 start ecosystem.config.js     then   pm2 save
// The API reads its settings from api/.env.
const path = require('path');
const root = __dirname;
const web = (name, dir, port) => ({
    name, cwd: root, script: path.join(root, 'serve.js'), args: `${path.join(root, 'web', dir)} ${port}`,
    autorestart: true, max_restarts: 10, restart_delay: 3000,
});
module.exports = {
    apps: [
        { name: 'eps-api', cwd: path.join(root, 'api'), script: 'index.js', autorestart: true, max_restarts: 10, restart_delay: 3000 },
        web('eps-external', 'external', 9000),
        web('eps-internal', 'internal', 9001),
        web('eps-kiosk', 'kiosk', 9002),
    ],
};
