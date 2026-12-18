// The watcher: a small separate program (pm2 app "eps-watch") that checks every minute that the system answers, and sends an email
// when it does not. It is not part of the API on purpose: when the API is down, the API cannot tell anyone.
//
//   * the API (through nginx, the way every app reaches it) must answer /api/health with "ok", and the portal and the staff app
//     must answer at all;
//   * after 3 failed checks in a row (about 3 minutes) it emails ALERT_EMAIL, again at most once an hour while it stays down, and
//     once more when it is back;
//   * once a day, if the disk holding the data has less than 10% (or 5 GB) free, it says so.
//
// Settings are read from the API's own .env (MAIL_USER and MAIL_PASS send the mail, ALERT_EMAIL is where it goes: one address, or
// several separated by commas). With no ALERT_EMAIL it only writes to its log. Nothing else is needed.
const path = require('path');
const fs = require('fs');
const http = require('http');
const dotenv = require('dotenv');
const nodemailer = require('nodemailer');

dotenv.config({ path: process.env.EPS_ENV_FILE || path.resolve(__dirname, '..', 'api', '.env') });

const EVERY_MS = 60e3;
const FAILS_BEFORE_ALERT = 3;
const REPEAT_MS = 60 * 60e3;
const TARGETS = [
    { name: 'the API', url: process.env.HEALTH_API_URL || 'http://127.0.0.1:1000/api/health', ok: (body) => /"status"\s*:\s*"ok"/.test(body) },
    { name: 'the citizen portal', url: process.env.HEALTH_PORTAL_URL || 'http://127.0.0.1:9000/', ok: () => true },
    { name: 'the staff app', url: process.env.HEALTH_STAFF_URL || 'http://127.0.0.1:9001/', ok: () => true },
];
const DATA_DIR = process.env.HEALTH_DISK_PATH || path.resolve(__dirname, '..');

const log = (...a) => console.log(new Date().toISOString(), ...a);
const recipients = () => String(process.env.ALERT_EMAIL || '').split(',').map((s) => s.trim()).filter(Boolean);

const send = async (subject, text) => {
    const to = recipients();
    if (!to.length) { log('(no ALERT_EMAIL: not emailed)', subject); return; }
    try {
        const transporter = nodemailer.createTransport({
            service: 'gmail', auth: { user: process.env.MAIL_USER, pass: process.env.MAIL_PASS },
            connectionTimeout: 15000, greetingTimeout: 15000, socketTimeout: 30000,
        });
        await transporter.sendMail({ from: `ePS monitor <${process.env.MAIL_USER}>`, to: to.join(','), subject, text });
        log('emailed:', subject);
    } catch (error) {
        log('the alert could not be emailed:', error.message);
    }
};

const get = (url) => new Promise((resolve) => {
    const req = http.get(url, { timeout: 8000, headers: { 'User-Agent': 'eps-watch' } }, (res) => {
        let body = '';
        res.on('data', (c) => { if (body.length < 2000) body += c; });
        res.on('end', () => resolve({ status: res.statusCode, body }));
    });
    req.on('timeout', () => { req.destroy(new Error('no answer in 8 seconds')); });
    req.on('error', (error) => resolve({ error: error.message }));
});

const state = { fails: 0, alertedAt: 0, down: false, firstFailAt: 0, lastProblems: [], diskAlertDay: '' };

const check = async () => {
    const problems = [];
    for (const t of TARGETS) {
        const r = await get(t.url);
        if (r.error) problems.push(`${t.name} did not answer (${r.error})`);
        else if (r.status !== 200 || !t.ok(r.body)) problems.push(`${t.name} answered with ${r.status}${t.name === 'the API' ? ' and not "ok" (the database may be down)' : ''}`);
    }
    return problems;
};

const checkDisk = async () => {
    const day = new Date().toISOString().slice(0, 10);
    if (state.diskAlertDay === day || typeof fs.statfs !== 'function') return;
    fs.statfs(DATA_DIR, (error, s) => {
        if (error) return;
        const free = s.bavail * s.bsize; const total = s.blocks * s.bsize;
        if (total && (free / total < 0.10 || free < 5 * 1024 ** 3)) {
            state.diskAlertDay = day;
            send('ePS: the server disk is nearly full', `Only ${(free / 1024 ** 3).toFixed(1)} GB (${Math.round((free / total) * 100)}%) is free on the disk that holds the ePS data. Photos, backups and the database need room: free some space soon.`);
        }
    });
};

const tick = async () => {
    try {
        const problems = await check();
        if (!problems.length) {
            if (state.down) {
                const minutes = Math.round((Date.now() - state.firstFailAt) / 60e3);
                log('recovered after about', minutes, 'minutes');
                if (state.alertedAt) await send('ePS: back to normal', `The system answers again (it was not answering for about ${minutes} minutes).`);
            }
            Object.assign(state, { fails: 0, down: false, alertedAt: 0, lastProblems: [] });
        } else {
            if (!state.fails) state.firstFailAt = Date.now();
            state.fails++; state.down = true; state.lastProblems = problems;
            log(`check failed (${state.fails} in a row):`, problems.join('; '));
            if (state.fails >= FAILS_BEFORE_ALERT && Date.now() - state.alertedAt > REPEAT_MS) {
                state.alertedAt = Date.now();
                await send('ePS: the system is not answering', `Since about ${new Date(state.firstFailAt).toLocaleString()}:\n\n- ${problems.join('\n- ')}\n\nLook at the server (SRV-EPS-AI): pm2 status, and pm2 logs eps-api.`);
            }
        }
        await checkDisk();
    } catch (error) {
        log('the check itself failed:', error.message);
    }
};

log('eps-watch started; alerts go to', recipients().length ? recipients().join(', ') : '(nobody: ALERT_EMAIL is not set)');
setInterval(tick, EVERY_MS);
setTimeout(tick, 5000);
