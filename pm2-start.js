#!/usr/bin/env node
// Starts the whole EPS suite under PM2 on its fixed ports.
//   node pm2-start.js            free the ports, then (re)start every app
//   node pm2-start.js --kill     only free the ports and remove the apps from PM2
//
// 1. removes the apps this file lists from PM2 (so PM2 stops respawning them),
// 2. kills whatever else is listening on their ports (a stray dev server, an old nodemon, ...) with its children,
// 3. starts ecosystem.config.js and saves the list.
const { execSync } = require('child_process');
const path = require('path');

const ROOT = __dirname;
const apps = require('./ecosystem.config.js').apps;
const ports = [1000, 9000, 9001, 9002];
const win = process.platform === 'win32';

const run = (cmd, opts = {}) => execSync(cmd, { cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'], encoding: 'utf8', ...opts });
const quiet = (cmd) => { try { return run(cmd); } catch (e) { return ''; } };

const listeners = (port) => {
  const pids = new Set();
  if (win) {
    for (const line of quiet('netstat -ano -p tcp').split(/\r?\n/)) {
      const cols = line.trim().split(/\s+/);
      if (cols[0] === 'TCP' && cols[3] === 'LISTENING' && cols[1].endsWith(`:${port}`)) pids.add(Number(cols[4]));
    }
  } else {
    quiet(`lsof -t -iTCP:${port} -sTCP:LISTEN`).split(/\s+/).filter(Boolean).forEach((p) => pids.add(Number(p)));
  }
  pids.delete(0);
  pids.delete(process.pid);
  return [...pids];
};
const kill = (pid) => quiet(win ? `taskkill /PID ${pid} /T /F` : `kill -9 ${pid}`);

console.log('Removing the apps from PM2...');
for (const a of apps) quiet(`pm2 delete ${a.name}`);

console.log(`Freeing ports ${ports.join(', ')}...`);
for (const port of ports) {
  const pids = listeners(port);
  pids.forEach(kill);
  console.log(`  ${port}: ${pids.length ? `killed ${pids.join(', ')}` : 'free'}`);
}

if (process.argv.includes('--kill')) process.exit(0);

for (let i = 0; i < 20 && ports.some((p) => listeners(p).length); i++) quiet(win ? 'ping -n 2 127.0.0.1' : 'sleep 1');
const stuck = ports.filter((p) => listeners(p).length);
if (stuck.length) { console.error(`Could not free: ${stuck.join(', ')}`); process.exit(1); }

console.log('Starting...');
console.log(run(`pm2 start ${path.join(ROOT, 'ecosystem.config.js')}`));
quiet('pm2 save');
console.log(run('pm2 status'));
console.log(apps.map((a) => `  ${a.name}`).join('\n'));
