const express = require('express');
const router = express.Router();

const multer = require('multer');
const uploadFilter = require('../utils/uploadFilter');

const storage = multer.memoryStorage();
// Evidence photos are processed by sharp (see saveComplaintFiles in the controller), which only
// ever produces PNG/JPEG output — images only, and capped, so this couldn't be used to buffer
// arbitrarily large or arbitrary-type files into memory (memoryStorage) unauthenticated.
const upload = multer({
    storage,
    limits: uploadFilter.limits(),
    fileFilter: uploadFilter.picturesOnly
});

const { verifyToken, softAuth, validateApiKey, requireRole } = require('../middlewares/AuthMiddleware');
const featureGate = require('../middlewares/featureGate');
const { validateForm } = require('../middlewares/ComplaintValidator');
const { otpLimiter, aiLimiter } = require('../middlewares/rateLimiter');
const checkUploads = require('../middlewares/checkUploads');
const microCache = require('../middlewares/microCache');

module.exports = (ComplaintController) => {

    const router = express.Router();
    router.use(featureGate.readOnly('feedback', ['POST /sentiments/read']));

    // validateApiKey before upload.array — an unauthenticated/wrong-key request should be
    // rejected before multer spends any effort parsing (and buffering into memory) its body.
    // otpLimiter on every endpoint that takes an OTP (alone, for /otp/validate, or paired with a
    // reference number for track/claim) as its proof — all guess-able short codes, throttled per IP.
    // Filing needs a verified account (POST /account below). The guest email-code filing (/otp/send, /otp/validate)
    // is closed: the kiosk and the mobile app no longer file for guests either.
    const accountRequired = (req, res) => res.status(403).json({ message: 'Sign in with a verified account to file feedback.' });
    // 30 s of reuse per account for the dashboard figures (many queries each; a crowd opening the home page repeats them)
const dashboardCache = require('../middlewares/userCache')(30);
router.post('/otp/send', validateApiKey, accountRequired);
    router.post('/otp/validate', validateApiKey, accountRequired);
    router.get('/track/:referenceNo', validateApiKey, otpLimiter, ComplaintController.trackComplaint);

    router.post('/account', verifyToken, upload.array('files', 5), checkUploads(), ComplaintController.createAccountComplaint);
    router.post('/claim', verifyToken, otpLimiter, ComplaintController.claimComplaint);
    // Super/admin filing a complaint on a citizen's behalf (walk-in/phone) — distinct from
    // createComplaint below, which assigns offices to a complaint that already exists.
    router.post('/staff', verifyToken, requireRole('super', 'admin'), upload.array('files', 5), checkUploads(), ComplaintController.createStaffComplaint);
    // Editing a staff-filed complaint's content/citizen info/evidence — see editStaffComplaint's
    // own via==='staff' + not-finalized guard for why this can't touch a citizen-filed one.
    router.patch('/:id/edit', verifyToken, requireRole('super', 'admin'), upload.array('files', 5), checkUploads(), ComplaintController.editStaffComplaint);
    router.post('/', verifyToken, requireRole('super', 'admin'), ComplaintController.createComplaint);

    router.get('/', verifyToken, ComplaintController.getAllComplaints);
    // Must come before /:id — otherwise Express would treat "analytics" as an :id. Open to every
    // staff role — getAnalytics itself scopes the data (whole system for super/admin, one
    // office for workstation).
    router.get('/analytics', verifyToken, dashboardCache, ComplaintController.getAnalytics);
    router.post('/sentiments/read', verifyToken, requireRole('super', 'admin'), aiLimiter, ComplaintController.readSentiments);
    router.get('/sentiments/read', verifyToken, requireRole('super', 'admin'), ComplaintController.getSentimentRun);
    // Also before /:id, same reasoning — feeds the overview's "feedback locations" map. Open to
    // every staff role, scoped the same way getAnalytics is (own office only for workstation).
    router.get('/locations', verifyToken, dashboardCache, ComplaintController.getComplaintLocations);
    // The random current feedback shown to visitors who are not signed in (API key only). Before /:id.
    router.get('/public/feed', validateApiKey, softAuth, microCache(15), ComplaintController.publicFeed);
    router.get('/:id', verifyToken, ComplaintController.getComplaintDetail);
    // Assignment is a super/admin-only module.
    router.get('/:id/suggest-office', verifyToken, requireRole('super', 'admin'), aiLimiter, ComplaintController.suggestOffice);
    router.patch('/:id/office', verifyToken, requireRole('super', 'admin'), ComplaintController.reassignOffice);
    // The one-time 3-day extension: the office handling the feedback (or a super/admin) asks for it.
    router.post('/:id/extension', verifyToken, requireRole('workstation', 'super', 'admin'), ComplaintController.requestExtension);
    // An office hands the feedback over to other offices, with a reason; its own part of the trail ends there.
    router.post('/:id/handoff', verifyToken, requireRole('workstation'), ComplaintController.handOff);
    // A signed-in citizen cancels their own feedback before it is completed.
    router.post('/:id/cancel', verifyToken, ComplaintController.cancelOwnComplaint);
    router.patch('/:id/status', verifyToken, requireRole('super', 'admin'), ComplaintController.updateStatus);
    // Advisory-only read, same audience as the status action it feeds (see
    // utils/completionSuggestion.js) — never changes anything itself.
    // Staff who can answer a feedback: a suggested solution and draft reply from THEIR office's mandate and the thread (advice only).
    router.get('/:id/reply-suggestion', verifyToken, requireRole('workstation', 'super', 'admin'), aiLimiter, ComplaintController.getReplySuggestion);
    router.get('/:id/analysis', verifyToken, requireRole('workstation', 'super', 'admin'), aiLimiter, ComplaintController.getFeedbackAnalysis);
    router.get('/:id/completion-suggestion', verifyToken, requireRole('super', 'admin'), aiLimiter, ComplaintController.getCompletionSuggestion);
    // Super/admin — same audience as updateStatus/completion-suggestion above; reversing an
    // already-completed, citizen-notified finalization stays supervisor-only, just not narrower
    // than finalizing one in the first place.
    router.patch('/:id/reopen', verifyToken, requireRole('super', 'admin'), ComplaintController.reopen);

    return router;

};
