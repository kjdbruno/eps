// The outbox: sending an email in the background.
//
// A request that has to send an email (a verification code, an update on someone's feedback) used to wait for the mail server, which
// can take seconds, or until it timed out. Now it only saves the email as a row in `mailjobs` (a few milliseconds) and carries on; a
// worker in this server sends it a moment later. An email that fails is tried again later, 30 seconds, 2 minutes, 10 minutes, 30
// minutes, 2 hours and 6 hours after the last try, and then given up. Because the outbox is in the database, an email waiting when
// the server restarts is not lost.
//
//   enqueue({ to, subject, html, text, from, kind })   saves it, returns at once (the id of the job)
//   start()                                            the worker, once, when the server starts
//   stats()                                            how many are waiting / failed (the Maintenance page shows it)
//
// The words of an email are removed from the row as soon as it is sent or given up: they may hold a verification code or a temporary
// password, and there is no reason to keep them.
const { Op } = require('sequelize');
const { MailJob } = require('../models');
const transporter = require('./mailer');
const mailFrom = require('./mailFrom');

const BACKOFF_MS = [30e3, 2 * 60e3, 10 * 60e3, 30 * 60e3, 2 * 3600e3, 6 * 3600e3];
const MAX_ATTEMPTS = BACKOFF_MS.length;
const BATCH = 5;
const TICK_MS = 2000;
// a failure that says the mail server itself cannot be reached: stop trying the others for a minute instead of waiting for each one
const SERVER_DOWN = new Set(['ETIMEDOUT', 'ECONNECTION', 'ESOCKET', 'EDNS', 'ECONNREFUSED', 'EAUTH', 'ENOTFOUND', 'ECONNRESET']);

let running = false;
let again = false; // something was queued while the worker was busy
let pausedUntil = 0;
let timer = null;

const enqueue = async ({ to, subject, html, text, from, kind }) => {
    const job = await MailJob.create({
        kind: kind || null, toAddress: to, fromAddress: from || null, subject, html: html || null, text: text || null,
        status: 'pending', attempts: 0, nextAttemptAt: new Date(),
    });
    // do not wait for the next tick: start sending now, in the background
    setImmediate(() => tick().catch(() => {}));
    return job.id;
};

const tick = async () => {
    if (running) { again = true; return; }
    if (Date.now() < pausedUntil) return;
    running = true;
    again = false;
    try {
        const due = await MailJob.findAll({
            where: { status: 'pending', nextAttemptAt: { [Op.lte]: new Date() } },
            order: [['id', 'ASC']], limit: BATCH,
        });
        for (const job of due) {
            // taken by this worker only if it is still waiting (a second server on the same database would not send it twice)
            const [taken] = await MailJob.update({ status: 'sending' }, { where: { id: job.id, status: 'pending' } });
            if (!taken) continue;
            try {
                await transporter.sendMail({
                    from: job.fromAddress || mailFrom(), to: job.toAddress, subject: job.subject,
                    html: job.html || undefined, text: job.text || undefined,
                });
                await MailJob.update({ status: 'sent', sentAt: new Date(), attempts: job.attempts + 1, html: null, text: null, lastError: null }, { where: { id: job.id } });
            } catch (error) {
                const attempts = job.attempts + 1;
                const final = attempts >= MAX_ATTEMPTS;
                // by id, not job.update(): the loaded row still says 'pending', so Sequelize would not write the status back
                await MailJob.update({
                    status: final ? 'failed' : 'pending', attempts,
                    lastError: String((error && error.message) || error).slice(0, 500),
                    nextAttemptAt: new Date(Date.now() + BACKOFF_MS[Math.min(attempts - 1, BACKOFF_MS.length - 1)]),
                    ...(final ? { html: null, text: null } : {}),
                }, { where: { id: job.id } });
                console.error(`[mail] email ${job.id} to ${job.toAddress}: attempt ${attempts}/${MAX_ATTEMPTS} failed: ${error && error.message}${final ? ' (given up)' : ''}`);
                if (error && SERVER_DOWN.has(error.code)) { pausedUntil = Date.now() + 60e3; break; }
            }
        }
    } catch (error) {
        console.error('[mail] the outbox could not be read:', error.message);
    } finally {
        running = false;
        if (again) setImmediate(() => tick().catch(() => {}));
    }
};

// old rows are not kept: sent ones a week, given-up ones a month
const cleanup = async () => {
    const day = 86400e3;
    await MailJob.destroy({ where: { status: 'sent', updatedAt: { [Op.lt]: new Date(Date.now() - 7 * day) } } });
    await MailJob.destroy({ where: { status: 'failed', updatedAt: { [Op.lt]: new Date(Date.now() - 30 * day) } } });
};

const start = async () => {
    if (timer) return;
    // an email that was being sent when the server stopped is sent again
    await MailJob.update({ status: 'pending' }, { where: { status: 'sending' } }).catch((e) => console.error('[mail] outbox not ready:', e.message));
    timer = setInterval(() => tick().catch(() => {}), TICK_MS);
    timer.unref();
    tick().catch(() => {});
};

const stats = async () => {
    const rows = await MailJob.findAll({ attributes: ['status', [MailJob.sequelize.fn('COUNT', MailJob.sequelize.col('id')), 'n']], group: ['status'], raw: true });
    const by = Object.fromEntries(rows.map((r) => [r.status, Number(r.n)]));
    const oldest = await MailJob.findOne({ where: { status: { [Op.in]: ['pending', 'sending'] } }, order: [['id', 'ASC']], attributes: ['createdAt'], raw: true });
    return { waiting: (by.pending || 0) + (by.sending || 0), failed: by.failed || 0, sent: by.sent || 0, oldestWaitingSince: oldest ? oldest.createdAt : null };
};

module.exports = { enqueue, start, stats, cleanup, _tick: tick };
