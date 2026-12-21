const express = require('express');
const router = express.Router();

const { register, verify, resend, login, googleSignIn, googleComplete, forgotPassword, verifyResetCode, resetPassword, closeAccount, getProfile, updateProfile } = require('../controllers/CitizenController');
const { verifyToken, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const { validateGoogleToken, validateGoogleComplete, validateRegister, validateVerify, validateEmailOnly, validateLogin, validateVerifyResetCode, validateResetPassword, validateProfile } = require('../middlewares/CitizenValidator');
const { loginLimiter, otpLimiter, registerLimiter } = require('../middlewares/rateLimiter');

router.post('/register', validateApiKey, registerLimiter, validateRegister, register);
router.post('/verify', validateApiKey, otpLimiter, validateVerify, verify);
router.post('/resend', validateApiKey, otpLimiter, validateEmailOnly, resend);
router.post('/login', validateApiKey, loginLimiter, validateLogin, login);
// "Continue with Google" (mobile): sign in with the Google ID token, then (new citizens) complete the profile.
router.post('/google', validateApiKey, loginLimiter, validateGoogleToken, googleSignIn);
router.post('/google/complete', validateApiKey, loginLimiter, validateGoogleComplete, googleComplete);
// otpLimiter on all three — forgot-password throttles how often a code can be requested per IP
// (same spirit as registerLimiter guarding against a mailer-spam script), verify-reset-code +
// reset-password both throttle guessing the 6-digit code itself (same as every other OTP-style
// code in this app) — verify-reset-code doesn't consume the code, so it needs its own guard just
// as much as the endpoint that does.
router.post('/forgot-password', validateApiKey, otpLimiter, validateEmailOnly, forgotPassword);
router.post('/verify-reset-code', validateApiKey, otpLimiter, validateVerifyResetCode, verifyResetCode);
router.post('/reset-password', validateApiKey, otpLimiter, validateResetPassword, resetPassword);

// "Delete my account" in the mobile app: shuts the account and clears its personal details; feedback stays (see closeAccount).
// "Edit my details" in the mobile app: name and contact number (the email is the sign-in and is not changed here).
router.get('/profile', validateApiKey, verifyToken, requireRole('citizen'), getProfile);
router.post('/profile', validateApiKey, verifyToken, requireRole('citizen'), validateProfile, updateProfile);

router.post('/close-account', validateApiKey, verifyToken, requireRole('citizen'), loginLimiter, closeAccount);

module.exports = (ComplaintController) => {
    router.get('/complaints', verifyToken, ComplaintController.getMyComplaints);
    return router;
};
