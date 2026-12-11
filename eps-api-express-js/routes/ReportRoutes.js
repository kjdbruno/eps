const express = require('express');
const router = express.Router();

const { getResponseTimeReport, getOfficePerformanceReport, getAccountPerformanceReport, getCsmReport, getActivityLog, getRecordHistory, getClientOverview, getPrescriptions, exportPdf } = require('../controllers/ReportController');
const { verifyToken } = require('../middlewares/AuthMiddleware');
const { pdfLimiter, aiLimiter } = require('../middlewares/rateLimiter');

// a few seconds of reuse per account: these tables cost many queries and a dashboard refresh or a crowd of viewers repeats them
const reportCache = require('../middlewares/userCache')(30);
router.get('/response-time', verifyToken, reportCache, getResponseTimeReport);
router.get('/office-performance', verifyToken, reportCache, getOfficePerformanceReport);
router.get('/account-performance', verifyToken, reportCache, getAccountPerformanceReport);
router.get('/csm', verifyToken, reportCache, getCsmReport);
router.get('/activity-log', verifyToken, getActivityLog);
router.get('/record-history', verifyToken, getRecordHistory);
// Home dashboard "Client" tiles — super/admin/monitoring (controller re-checks); ?period=&year=.
router.get('/client-overview', verifyToken, reportCache, getClientOverview);
// AI "Analyze Data" — super/admin only (the controller re-checks); respects ?period=&year=.
router.get('/prescriptions', verifyToken, aiLimiter, getPrescriptions);
// POST (not GET) — carries the already-rendered report payload (title/kpis/sections) the
// frontend is currently displaying, not just a couple of query params.
router.post('/export-pdf', verifyToken, pdfLimiter, exportPdf);

module.exports = router;
