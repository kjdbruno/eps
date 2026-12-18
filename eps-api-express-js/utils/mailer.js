// mailer.js
const nodemailer = require('nodemailer');
require('dotenv').config();

// The timeouts keep one slow mail server from holding a request (or the outbox worker) for minutes.
const transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: {
        user: process.env.MAIL_USER,
        pass: process.env.MAIL_PASS,
    },
    connectionTimeout: 15000,
    greetingTimeout: 15000,
    socketTimeout: 30000,
});

module.exports = transporter;
