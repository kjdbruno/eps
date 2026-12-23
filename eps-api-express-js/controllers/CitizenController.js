const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { Op } = require('sequelize');
const fs = require('fs');
const path = require('path');
const mailQueue = require('../utils/mailQueue');
const mailFrom = require('../utils/mailFrom');
const otpGenerator = require('../utils/otp');
const { User, Citizen, ComplaintDetail, DeviceToken, SosAlert, SosAlertLocation, sequelize } = require('../models');
const googleAuth = require('../utils/googleAuth');
const sms = require('../utils/sms');

const sendVerificationEmail = async (email, code) => {
    const templatePath = path.join(__dirname, '../templates/otp.html');
    let html = fs.readFileSync(templatePath, 'utf8');
    html = html.replace('{{ otp }}', code);

    // saved in the outbox and sent in the background (tried again if the mail server is down): the request does not wait for it
    await mailQueue.enqueue({ from: mailFrom(), to: email, subject: 'Verify your email', html, kind: 'verify-email' });
};

// The verification code goes by text message first, and by email when that is not possible (or the citizen asks for email).
// Returns which one it was.
const sendVerificationCode = async ({ email, phoneNo, code, allowSms }) => {
    const text = `Your eParticipation verification code is ${code}. Do not share it with anyone. - City of San Fernando, La Union`;
    if (allowSms && await sms.send(phoneNo, text)) return 'sms';
    await sendVerificationEmail(email, code);
    return 'email';
};

// An account that already holds somebody's feedback (filed for them by staff, or carried over from the old system) is only handed
// over through its email inbox: a text to whatever number was typed in would give it to anyone who knows the email address.
const inboxOnly = async (citizen) => citizen.origin === 'legacy' || (await ComplaintDetail.count({ where: { userId: citizen.userId } })) > 0;

const sentAnswer = (channel, email, phoneNo) => (channel === 'sms'
    ? { channel, sentTo: sms.maskMobile(phoneNo), message: 'We sent the verification code to your mobile number by text message.' }
    : { channel, sentTo: email, message: 'We sent the verification code to your email.' });

const issueToken = (user) => jwt.sign({ id: user.id, role: user.role }, process.env.JWT_SECRET, { expiresIn: '4h' });

const RESET_CODE_TTL_MINUTES = 15;

const sendResetPasswordEmail = async (email, code) => {
    const templatePath = path.join(__dirname, '../templates/reset-password.html');
    let html = fs.readFileSync(templatePath, 'utf8');
    html = html.replace('{{ code }}', code);

    await mailQueue.enqueue({ from: mailFrom(), to: email, subject: 'Reset your password', html, kind: 'reset-password' });
};

// See AuthController.js's DUMMY_HASH for why — bcrypt.compare()'d against whenever the email
// doesn't match any citizen, so "no such account" and "wrong password" take the same time and
// return the exact same response, instead of "Account not found" being a free way to check
// whether an email is registered.
const DUMMY_HASH = bcrypt.hashSync('no-such-citizen-placeholder', 10);

// The frontend only receives the User row from a JWT-issuing endpoint; fold in the
// Citizen-only fields (email/phoneNo) so the client has a complete profile without a second call,
// and strip the password hash — it has no business leaving the server.
const withProfile = (citizen) => {
    const { password, ...user } = citizen.user.toJSON();
    return { ...user, email: citizen.email, phoneNo: citizen.phoneNo, googleLinked: !!citizen.googleSub, hasPassword: !!citizen.user.password };
};

// "Continue with Google": the token that carries a Google sign-in from the phone's first call to the profile step
// (contact number) that creates the account. Signed with its own key, so it can never be used as a session token.
const PROFILE_TOKEN_TTL = '15m';
const profileKey = () => `${process.env.JWT_SECRET}|google-profile`;

const googleFailure = (res, error) => {
    if (error instanceof googleAuth.GoogleTokenError) {
        if (error.code === 'unverified') return res.status(403).json({ message: 'Google has not verified the email of that account, so it cannot be used here.' });
        if (error.code === 'invalid') return res.status(401).json({ message: 'Google sign-in could not be confirmed. Please try again.' });
        console.error('Google sign-in: could not reach Google to check the token:', error.message);
        return res.status(503).json({ message: 'Google sign-in is not available right now. Please try again later or sign in with your email.' });
    }
    console.error('Google sign-in failed:', error);
    return res.status(500).json({ message: 'Server error.', error: error.message });
};

const googleOff = (res) => res.status(503).json({ message: 'Google sign-in is not set up yet. Please sign in with your email.' });

module.exports = {
    register: async (req, res) => {
        const { firstname, lastname, email, phoneNo, password } = req.body;

        try {
            const existing = await Citizen.findOne({ where: { email }, include: { model: User, as: 'user' } });

            if (existing && existing.isVerified) {
                return res.status(409).json({
                    errors: [{ type: 'field', value: email, msg: 'Email is already registered. Please log in instead.', path: 'email', location: 'body' }],
                });
            }

            const code = otpGenerator();

            // Text message first. The email fallback goes to the outbox (sent in the background and tried again if the mail server is
            // down), so a registration never waits for the mail server.
            const allowSms = !existing || !(await inboxOnly(existing));
            const channel = await sendVerificationCode({ email, phoneNo, code, allowSms });

            const hashedPassword = await bcrypt.hash(password, 10);

            if (existing) {
                // Unverified account from a previous, abandoned registration attempt — refresh it.
                await existing.user.update({ firstname, lastname, password: hashedPassword });
                await existing.update({ phoneNo, verificationCode: code, verificationChannel: channel });
            } else {
                const user = await User.create({ firstname, lastname, password: hashedPassword, role: 'citizen' });
                await Citizen.create({ userId: user.id, email, phoneNo, verificationCode: code, verificationChannel: channel, isVerified: false });
            }

            return res.status(201).json(sentAnswer(channel, email, phoneNo));
        } catch (error) {
            console.error('Error registering citizen:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    verify: async (req, res) => {
        const { email, code } = req.body;

        try {
            const citizen = await Citizen.findOne({
                where: { email, verificationCode: code, isVerified: false },
                include: { model: User, as: 'user' }
            });

            if (!citizen) {
                return res.status(400).json({ message: 'Invalid or expired verification code.' });
            }

            await citizen.update({ isVerified: true, verifiedAt: new Date(), verificationCode: null });

            await citizen.user.update({ lastLoginAt: new Date() });
            const token = issueToken(citizen.user);
            return res.status(200).json({ message: 'Account verified successfully.', user: withProfile(citizen), token });
        } catch (error) {
            console.error('Error verifying citizen:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    resend: async (req, res) => {
        const { email } = req.body;

        try {
            const citizen = await Citizen.findOne({ where: { email, isVerified: false } });

            if (!citizen) {
                return res.status(404).json({ message: 'No pending verification found for this email.' });
            }

            const code = otpGenerator();
            // { channel: 'email' } is "I did not get the text"
            const allowSms = req.body.channel !== 'email' && !(await inboxOnly(citizen));
            const channel = await sendVerificationCode({ email, phoneNo: citizen.phoneNo, code, allowSms });
            await citizen.update({ verificationCode: code, verificationChannel: channel });

            return res.status(200).json(sentAnswer(channel, email, citizen.phoneNo));
        } catch (error) {
            console.error('Error resending verification:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    login: async (req, res) => {
        const { email, password } = req.body;

        try {
            const citizen = await Citizen.findOne({ where: { email }, include: { model: User, as: 'user' } });

            // Always run a real bcrypt.compare, win or lose — see DUMMY_HASH above. Every
            // account-status check below (unverified/disabled) only runs once the password is
            // already confirmed correct, so none of them can be used to probe whether an email is
            // registered without also knowing its password.
            const isMatch = await bcrypt.compare(password || '', citizen?.user?.password || DUMMY_HASH);
            if (!citizen || !isMatch) {
                return res.status(401).json({
                    errors: [{ type: 'field', value: '', msg: 'Invalid username or password.', path: 'email', location: 'body' }],
                });
            }

            if (!citizen.isVerified) {
                return res.status(403).json({ message: 'Please verify your account before logging in.', notVerified: true, email });
            }

            if (!citizen.user.isActive) {
                return res.status(403).json({ message: 'This account has been disabled.' });
            }

            await citizen.user.update({ lastLoginAt: new Date() });
            const token = issueToken(citizen.user);
            return res.json({ user: withProfile(citizen), token });
        } catch (error) {
            console.error('Error logging in citizen:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    // "Delete my account" in the mobile app (App Store Guideline 5.1.1(v)). City policy keeps every
    // piece of feedback, so nothing the citizen filed, wrote or voted is removed: the account is
    // shut (it can never sign in again, and every open session ends on its next request) and the
    // personal details on it are cleared. Staff then see the feedback as filed by a closed account.
    // The email is replaced with a unique placeholder so the person can register again later with
    // the same address. Their password is asked again so a phone left signed in can't be used to
    // close someone's account.
    getProfile: async (req, res) => {
        try {
            const citizen = await Citizen.findOne({ where: { userId: req.userId }, include: { model: User, as: 'user' } });
            if (!citizen) return res.status(404).json({ message: 'Citizen account not found.' });
            return res.json({ user: withProfile(citizen) });
        } catch (error) {
            console.error('Error reading the citizen profile:', error);
            return res.status(500).json({ message: 'Server error.' });
        }
    },

    // Name and contact number only: the email is what they sign in with.
    updateProfile: async (req, res) => {
        const { firstname, lastname, phoneNo } = req.body;
        try {
            const citizen = await Citizen.findOne({ where: { userId: req.userId }, include: { model: User, as: 'user' } });
            if (!citizen) return res.status(404).json({ message: 'Citizen account not found.' });
            await sequelize.transaction(async (transaction) => {
                await citizen.user.update({ firstname, lastname }, { transaction });
                await citizen.update({ phoneNo }, { transaction });
            });
            return res.json({ message: 'Your details were saved.', user: withProfile(citizen) });
        } catch (error) {
            console.error('Error saving the citizen profile:', error);
            return res.status(500).json({ message: 'Server error.' });
        }
    },

    closeAccount: async (req, res) => {
        const { password, idToken } = req.body;

        try {
            const user = await User.findByPk(req.userId, { include: { model: Citizen, as: 'citizen' } });
            if (!user || user.role !== 'citizen' || !user.citizen) {
                return res.status(403).json({ message: 'Only a citizen account can be closed here.' });
            }

            // An account that signs in with Google has no password: it confirms closing with a fresh Google token
            // for the same Google account instead.
            let isMatch;
            if (user.citizen.googleSub && !user.password) {
                try {
                    const g = await googleAuth.verifyGoogleToken(idToken || '');
                    isMatch = g.sub === user.citizen.googleSub;
                } catch (e) {
                    if (e instanceof googleAuth.GoogleTokenError && e.code === 'unreachable') return googleFailure(res, e);
                    isMatch = false;
                }
            } else {
                isMatch = await bcrypt.compare(password || '', user.password || DUMMY_HASH);
            }
            if (!isMatch) {
                return res.status(401).json({
                    errors: [{ type: 'field', value: '', msg: user.citizen.googleSub && !user.password ? 'Confirm with the same Google account to close this account.' : 'Incorrect password.', path: 'password', location: 'body' }],
                });
            }

            // somebody who is waiting for help must not disappear from the dispatcher's screen
            if (await SosAlert.count({ where: { userId: user.id, status: ['open', 'acknowledged'] } })) {
                return res.status(409).json({ message: 'You have an SOS that is still open. Cancel it first.' });
            }

            await sequelize.transaction(async (transaction) => {
                // the positions sent with past SOS alerts are personal details too
                const alerts = await SosAlert.findAll({ where: { userId: user.id }, attributes: ['id'], transaction, raw: true });
                await SosAlertLocation.destroy({ where: { sosAlertId: alerts.map((a) => a.id) }, transaction });
                await SosAlert.update(
                    { latitude: null, longitude: null, accuracy: null, locatedAt: null },
                    { where: { userId: user.id }, transaction },
                );
                await user.citizen.update({
                    email: `closed-${user.id}@closed.invalid`,
                    phoneNo: '',
                    verificationCode: null,
                    resetPasswordCode: null,
                    resetPasswordExpiresAt: null,
                    googleSub: null,
                }, { transaction });
                await user.update({
                    firstname: 'Closed',
                    lastname: 'account',
                    username: null,
                    phoneNo: null,
                    avatar: null,
                    password: null,
                    isActive: false,
                    forceLogoutAt: new Date(),
                }, { transaction });
                await DeviceToken.destroy({ where: { userId: user.id }, transaction });
            });

            return res.status(200).json({ message: 'Your account has been closed.' });
        } catch (error) {
            console.error('Error closing citizen account:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    // "Continue with Google", step 1: the phone sends the ID token Google gave it. Known Google account (or an
    // ePS account with that same, Google-verified email): signed in. Otherwise nothing is created yet: the phone
    // gets a short-lived profile token plus the name Google knows, and asks the citizen for the rest (contact number)
    // in googleComplete.
    googleSignIn: async (req, res) => {
        if (!googleAuth.isConfigured()) return googleOff(res);
        try {
            const g = await googleAuth.verifyGoogleToken(req.body.idToken);

            let citizen = await Citizen.findOne({ where: { googleSub: g.sub }, include: { model: User, as: 'user' } });

            if (!citizen) {
                const byEmail = await Citizen.findOne({ where: { email: g.email }, include: { model: User, as: 'user' } });
                if (byEmail) {
                    if (!byEmail.user.isActive) return res.status(403).json({ message: 'This account has been disabled.' });
                    if (byEmail.googleSub && byEmail.googleSub !== g.sub) {
                        return res.status(409).json({ message: 'This email is already linked to another Google account.' });
                    }
                    // Google has confirmed this person owns the email, so the account is theirs. If it was never verified, or
                    // still has a temporary password somebody else knows (a seeded one), that old password dies here:
                    // otherwise whoever registered or was given it first could keep getting in.
                    // The same goes for one verified by text message: that proved a phone number, never this email address.
                    const dropPassword = !byEmail.isVerified || byEmail.verificationChannel === 'sms' || byEmail.user.mustChangePassword;
                    await sequelize.transaction(async (transaction) => {
                        await byEmail.update({ googleSub: g.sub, isVerified: true, verificationChannel: 'email', verifiedAt: byEmail.verifiedAt || new Date(), verificationCode: null }, { transaction });
                        if (dropPassword) {
                            await byEmail.user.update({ password: null, mustChangePassword: false, forceLogoutAt: new Date(Date.now() - 5000) }, { transaction });
                        }
                    });
                    citizen = byEmail;
                }
            }

            if (citizen) {
                if (!citizen.user.isActive) return res.status(403).json({ message: 'This account has been disabled.' });
                await citizen.user.update({ lastLoginAt: new Date() });
                const token = issueToken(citizen.user);
                return res.json({ user: withProfile(citizen), token });
            }

            const profileToken = jwt.sign(
                { purpose: 'google-profile', sub: g.sub, email: g.email, firstname: g.firstname, lastname: g.lastname },
                profileKey(),
                { expiresIn: PROFILE_TOKEN_TTL }
            );
            return res.json({ needsProfile: true, profileToken, firstname: g.firstname, lastname: g.lastname, email: g.email });
        } catch (error) {
            return googleFailure(res, error);
        }
    },

    // "Continue with Google", step 2 (a new citizen): the profile the citizen completed. The email comes from the
    // profile token, never from the request, so it is always the Google-verified one; the account starts verified.
    googleComplete: async (req, res) => {
        const { profileToken, firstname, lastname, phoneNo } = req.body;
        let p;
        try {
            p = jwt.verify(profileToken, profileKey());
            if (p.purpose !== 'google-profile' || !p.sub || !p.email) throw new Error('wrong token');
        } catch (e) {
            return res.status(401).json({ message: 'That took too long. Please continue with Google again.', expired: true });
        }

        try {
            const exists = await Citizen.findOne({ where: { [Op.or]: [{ googleSub: p.sub }, { email: p.email }] } });
            if (exists) return res.status(409).json({ message: 'An account with this email already exists. Please continue with Google again.', expired: true });

            const created = await sequelize.transaction(async (transaction) => {
                const user = await User.create({ firstname, lastname, password: null, role: 'citizen' }, { transaction });
                return Citizen.create({
                    userId: user.id, email: p.email, phoneNo, isVerified: true, verifiedAt: new Date(), googleSub: p.sub,
                }, { transaction });
            });

            const citizen = await Citizen.findByPk(created.id, { include: { model: User, as: 'user' } });
            await citizen.user.update({ lastLoginAt: new Date() });
            const token = issueToken(citizen.user);
            return res.status(201).json({ user: withProfile(citizen), token });
        } catch (error) {
            console.error('Error completing the Google profile:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    // Account recovery, step 1 of 2. Enumeration-safe by design — same convention as login's
    // DUMMY_HASH: the response is IDENTICAL whether or not this email is registered, so this
    // endpoint can never be used to check who has an account. A code is only actually generated
    // and emailed when a real match exists; every other path (no match, mailer failure) still
    // returns the same generic message.
    forgotPassword: async (req, res) => {
        const { email } = req.body;
        const genericResponse = { message: 'If that email is registered, a password reset code has been sent.' };

        try {
            const citizen = await Citizen.findOne({ where: { email } });
            if (citizen) {
                const code = otpGenerator();
                await citizen.update({
                    resetPasswordCode: code,
                    resetPasswordExpiresAt: new Date(Date.now() + RESET_CODE_TTL_MINUTES * 60000)
                });
                await sendResetPasswordEmail(email, code);
            }
            return res.status(200).json(genericResponse);
        } catch (error) {
            console.error('Error requesting password reset:', error);
            // Still the generic response — a mailer hiccup shouldn't reveal whether the email was
            // registered either.
            return res.status(200).json(genericResponse);
        }
    },

    // Account recovery, step 2 of 3 — lets the frontend confirm the code is right BEFORE asking
    // for a new password, rather than only finding out at the very end (same UX split
    // register/verify already uses). Unlike forgotPassword above, this one's response DOES differ
    // on failure ("invalid or expired code") — but that's fine here: reaching this step already
    // requires knowing both the email AND a code that was only ever sent to that email's inbox, so
    // there's nothing left to enumerate. Deliberately does NOT consume/clear the code — only
    // resetPassword below does that, and re-validates it independently regardless of whether this
    // step was called first, so skipping straight to resetPassword is never a weaker path.
    verifyResetCode: async (req, res) => {
        const { email, code } = req.body;

        try {
            const citizen = await Citizen.findOne({ where: { email, resetPasswordCode: code } });

            if (!citizen || !citizen.resetPasswordExpiresAt || new Date(citizen.resetPasswordExpiresAt) < new Date()) {
                return res.status(400).json({ message: 'Invalid or expired reset code.' });
            }

            return res.status(200).json({ message: 'Code verified.' });
        } catch (error) {
            console.error('Error verifying reset code:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },

    // Account recovery, step 3 of 3. Unlike forgotPassword above, this one's response DOES differ
    // on failure ("invalid or expired code") — but that's fine here: reaching this step already
    // requires knowing both the email AND a code that was only ever sent to that email's inbox, so
    // there's nothing left to enumerate.
    resetPassword: async (req, res) => {
        const { email, code, newPassword } = req.body;

        try {
            const citizen = await Citizen.findOne({
                where: { email, resetPasswordCode: code },
                include: { model: User, as: 'user' }
            });

            if (!citizen || !citizen.resetPasswordExpiresAt || new Date(citizen.resetPasswordExpiresAt) < new Date()) {
                return res.status(400).json({ message: 'Invalid or expired reset code.' });
            }

            const hashedPassword = await bcrypt.hash(newPassword, 10);
            // forceLogoutAt so any session started with the OLD (possibly compromised — that's
            // often exactly why someone resets a password) stays valid gets kicked, everywhere,
            // on its very next request — same mechanism AuthController.logout/UserController.
            // disableUser already use for the internal app, reused here since Citizen rows share
            // the same User table (and verifyToken's forceLogoutAt check) as staff accounts.
            await citizen.user.update({ password: hashedPassword, forceLogoutAt: new Date() });
            await citizen.update({ resetPasswordCode: null, resetPasswordExpiresAt: null });

            return res.status(200).json({ message: 'Password reset successfully. You can now log in with your new password.' });
        } catch (error) {
            console.error('Error resetting password:', error);
            return res.status(500).json({ message: 'Server error.', error: error.message });
        }
    },
};
