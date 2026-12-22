require('dotenv').config();
// refuse to start in production with settings that leave the system open (see utils/startupChecks.js)
require('./utils/startupChecks')();
const express = require('express');
const compression = require('compression');
const { maskServerErrors, errorHandler, notFound } = require('./middlewares/serverErrors');
const cors = require('cors');
const helmet = require('helmet');
const http = require('http');
const socketIo = require('socket.io');
const rateLimit = require('express-rate-limit');
const path = require('path');
const app = express();
const server = http.createServer(app);

// A connection that sends its request slowly, or never finishes it, would hold a slot for ever (the "slowloris" way of tying a server up).
// Node's defaults are generous; these close such connections. keepAliveTimeout stays above a reverse proxy's own (nginx: 60 s).
server.headersTimeout = 20 * 1000;
server.requestTimeout = 30 * 60 * 1000; // a photo upload or a report PDF takes seconds; only restoring a backup (uploading its file) takes long
server.keepAliveTimeout = 65 * 1000;
app.disable('x-powered-by');
// first, so that it also covers the refusals of everything below (the flood guard included)
app.use(require('./middlewares/keepErrors'));
// while a backup is being put back, everything but the Maintenance page's own calls is told to wait
app.use(require('./utils/maintenanceState').middleware);

// Behind a reverse proxy (nginx, IIS...) every request would look as if it came from the proxy, so the rate limits (sign-in, codes)
// would count all visitors together. TRUST_PROXY is how many proxies sit in front of this server (1 is usual); with it set, the
// real visitor address is read from X-Forwarded-For. Left unset, the address of the connection is used, as before.
if (process.env.TRUST_PROXY) {
  const hops = process.env.TRUST_PROXY.trim();
  app.set('trust proxy', /^\d+$/.test(hops) ? Number(hops) : hops === 'true');
}

// `origin: '*'` + `credentials: true` together is an invalid/dangerous combination — most
// browsers reject sending credentials to a wildcard origin, and where one doesn't, it defeats the
// point of CORS entirely. Set CORS_ORIGINS (comma-separated) to the real frontend origin(s) —
// e.g. "https://feedback.sanfernandocity.gov.ph,http://localhost:9000" — to get a real allowlist
// with credentials support. Left unset, OR explicitly set to "*", this falls back to the wide-open
// `*`, but WITHOUT `credentials: true` (this app authenticates via a Bearer token/API key header
// it attaches itself, not cookies, so credentialed CORS was never actually needed).
//
// The literal string "*" has to be special-cased here — the `cors` package only treats a bare
// string `'*'` as "allow everything"; an ARRAY containing just `'*'` (which is what
// `"*".split(',')` produces) instead makes it check whether the request's real Origin
// string-equals "*", which no browser's Origin header ever does, so every single origin — kiosk,
// external, internal, all of them — got rejected. That's the bug that broke the kiosk's CORS just
// now: someone set CORS_ORIGINS=* expecting the old wildcard behavior back.
const corsOriginsList = process.env.CORS_ORIGINS
  ? process.env.CORS_ORIGINS.split(',').map(o => o.trim()).filter(Boolean)
  : null;
const corsOrigins = corsOriginsList && !corsOriginsList.includes('*') ? corsOriginsList : null;
if (!corsOrigins) {
  console.warn('CORS_ORIGINS is not set (or is "*") — falling back to origin "*" (no credentials). Set CORS_ORIGINS to a comma-separated allowlist in .env for real per-origin CORS.');
}

const io = socketIo(server, {
  pingInterval: 25000,
  pingTimeout: 5000,
  serveClient: false, // the apps bundle their own client: do not also serve the library
  maxHttpBufferSize: 1e5, // a message here is a token or a few ids: 100 KB is plenty, and a bigger one is refused
    cors: corsOrigins
      ? { origin: corsOrigins, methods: ['GET', 'POST'], allowedHeaders: ['Content-Type'], credentials: true }
      : { origin: '*', methods: ['GET', 'POST'], allowedHeaders: ['Content-Type'] }
});

// the controllers tell connected screens when data changes (see utils/realtime.js)
require('./utils/realtime').setIo(io);

// Middleware
// crossOriginResourcePolicy defaults to 'same-origin', which would block the internal/external
// Quasar apps (a different origin, by design — see the CORS setup above) from loading anything
// this server serves directly: avatar images under /uploads, generated PDFs, etc. Everything
// else helmet sets by default (X-Content-Type-Options, frameguard, HSTS, etc.) is safe as-is for
// a pure JSON/asset API with no HTML pages of its own.
app.use(helmet({
  crossOriginResourcePolicy: { policy: 'cross-origin' },
  crossOriginEmbedderPolicy: false,
}));
app.use(cors(corsOrigins
  ? { origin: corsOrigins, methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'], credentials: true }
  : { origin: '*', methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'] }
));
// answers are sent compressed (the lists and reports are large JSON)
app.use(compression());
// What the API answers is about people (feedback, accounts, names): a browser or a proxy in between must never keep a copy of it.
// The public pictures under /uploads are the exception and set their own cache (below).
app.use('/api', (req, res, next) => {
  res.set('Cache-Control', 'no-store');
  next();
});
// Flood guard for the whole API, per visitor address: far above what a person (or a whole office behind one address) does, so only
// a script ever meets it. The sign-in, code and registration routes have their own, much stricter, limits.
app.use('/api', rateLimit({
  windowMs: 60 * 1000,
  limit: parseInt(process.env.RATE_LIMIT_PER_MINUTE || '1500', 10),
  standardHeaders: true,
  legacyHeaders: false,
  message: { message: 'Too many requests. Please slow down and try again in a moment.' },
}));
// Is the server up, and can it reach its database? Nothing private: it is what the monitor on the server (runtime/healthwatch.js) asks.
app.get('/api/health', async (req, res) => {
  try {
    await sequelize.query('SELECT 1');
    res.json({ status: 'ok', uptimeSeconds: Math.round(process.uptime()) });
  } catch (error) {
    res.status(503).json({ status: 'down' });
  }
});
// a 5xx never tells a visitor what the database said (production only, see middlewares/serverErrors.js)
app.use(maskServerErrors);
// Photos and files are uploaded as multipart (limited per file in the routes), so a JSON body has no reason to be big. Only the
// report PDF export sends a real document as JSON (every row of the report on screen): it alone may be larger, and it is declared
// before the general reader so that the general one only ever sees what is left.
app.use('/api/report/export-pdf', express.json({ limit: '8mb' }));
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ limit: '1mb', extended: true }));

// The one database connection pool is the one the models use (models/index.js, sized by config/config.js): this used to open a second
// pool of its own just to say "connected".
const { sequelize } = require('./models');
sequelize.authenticate()
  .then(() => {
    console.log('✅ Database connected successfully');
    // evidence that is still stored inside the database is moved into the private storage folder (in the background)
    require('./utils/legacyFileMigration').run().catch((error) => console.error('[files] migration stopped:', error));
    // anonymous feedback that has no animal name yet gets one
    require('./utils/anonymousAlias').backfill().catch((error) => console.error('[anonymous] names not given:', error));
    // emails are sent from the outbox in the background; the daily backup reminder runs on a timer
    require('./utils/mailQueue').start();
    require('./utils/scheduler').start();
  })
  .catch(err => console.error('❌ Database connection error:', err));

// Routes
const AuthRoutes = require('./routes/AuthRoutes');
const AuthController = require('./controllers/AuthController');
const Auth = AuthController(io);
app.use('/api', AuthRoutes(Auth));

const UserRoutes = require('./routes/UserRoutes');
const UserController = require('./controllers/UserController');
const User = UserController(io);
app.use('/api/preference/user', UserRoutes(User));
app.use('/api/preference/office', require('./routes/OfficeRoutes'));
app.use('/api/preference/complainttype', require('./routes/ComplaintTypeRoutes'));
app.use('/api/preference/holiday', require('./routes/HolidayRoutes'));
app.use('/api/announcement', require('./routes/AnnouncementRoutes'));
app.use('/api/directory', require('./routes/DirectoryRoutes'));
app.use('/api/sos', require('./routes/SosRoutes')(require('./controllers/SosController')(io)));
app.use('/api/preference/canned', require('./routes/CannedMessageRoutes'));
app.use('/api/preference/soscategory', require('./routes/SosCategoryRoutes'));
app.use('/api/features', require('./routes/FeatureRoutes').open);
app.use('/api/weather', require('./routes/WeatherRoutes'));
app.use('/api/preference/features', require('./routes/FeatureRoutes').manage);
app.use('/api/preference/clients', require('./routes/ClientAccountRoutes'));
app.use('/api/change-password', require('./routes/PasswordRoutes'));
app.use('/api/feedback', require('./routes/FeedbackRoutes'))
app.use('/api/nav-badges', require('./routes/NavBadgeRoutes'))
app.use('/api/notification', require('./routes/NotificationRoutes'))
app.use('/api/device-token', require('./routes/DeviceTokenRoutes'))
app.use('/api/maintenance', require('./routes/MaintenanceRoutes'))

// avatars: cached for a week by the browser, never a directory listing or a hidden file
// evidence files: opened only through a signed, expiring link made for somebody who may see the feedback (utils/fileStore.js)
app.use('/api/file', require('./routes/FileRoutes'));

app.use('/uploads', express.static(path.join(__dirname, 'public/uploads'), { maxAge: '7d', index: false, dotfiles: 'deny' }));

const ComplaintRoutes = require('./routes/ComplaintRoutes');
const ComplaintController = require('./controllers/ComplaintController');
const Complaint = ComplaintController(io);
app.use('/api/complaint', ComplaintRoutes(Complaint));

const CitizenRoutes = require('./routes/CitizenRoutes');
app.use('/api/citizen', CitizenRoutes(Complaint));

const ResponseRoutes = require('./routes/ResponseRoutes');
const ResponseController = require('./controllers/ResponseController');
const ComplaintResponse = ResponseController(io);
app.use('/api/response', ResponseRoutes(ComplaintResponse));

app.use('/api/report', require('./routes/ReportRoutes'));

const KioskRatingRoutes = require('./routes/KioskRatingRoutes');
const KioskRatingController = require('./controllers/KioskRatingController');
const KioskRating = KioskRatingController(io);
app.use('/api/rating', KioskRatingRoutes(KioskRating));

const DiscussionRoutes = require('./routes/DiscussionRoutes');
const DiscussionController = require('./controllers/DiscussionController');
const DiscussionCtrl = DiscussionController(io);
app.use('/api/discussion', DiscussionRoutes(DiscussionCtrl));

const PollRoutes = require('./routes/PollRoutes');
const PollController = require('./controllers/PollController');
const PollCtrl = PollController(io);
app.use('/api/poll', PollRoutes(PollCtrl));

const TeamRoutes = require('./routes/TeamRoutes');
const TeamController = require('./controllers/TeamController');
const Team = TeamController(io);
app.use('/api/team', TeamRoutes(Team));

const MessageRoutes = require('./routes/MessageRoutes');
const MessageController = require('./controllers/MessageController');
const MessageCtrl = MessageController(io);
app.use('/api/messages', MessageRoutes(MessageCtrl));

require('./sockets')(io);

// anything that matched nothing, and anything that was thrown: a short JSON answer (never a stack trace)
app.use(notFound);
app.use(errorHandler);

// // Assuming your 'backend' folder is a direct sibling of 'frontend' within 'my-app/'
// // and this server.js/app.js is directly within 'backend/' or 'backend/dist/'
// const frontendBuildPath = path.join(__dirname, '..', '..', 'feedback-internal-quasar', 'dist', 'spa'); // Adjust as necessary

// // If 'app.js' is inside 'backend/dist/', then it's two levels up:
// // const frontendBuildPath = path.join(__dirname, '..', '..', 'frontend', 'build');

// console.log(`Serving frontend static files from: ${frontendBuildPath}`);
// app.use(express.static(frontendBuildPath));

// // --- Handle Frontend Client-Side Routing (e.g., React Router) ---
// // For any unhandled requests, serve the main index.html file
// // This allows client-side routing to take over for paths like /about, /dashboard, etc.
// app.get('*', (req, res) => {
//   res.sendFile(path.join(frontendBuildPath, 'index.html'));
// });
// const feedbackPath = path.join(__dirname, '..', '..', 'feedback-internal-quasar', 'dist', 'spa');
// app.use(express.static(feedbackPath));

// const kioskPath = path.join(__dirname, '..', '..', 'feedback-kiosk-quasar', 'dist', 'spa');
// app.use(express.static(kioskPath));

// app.use((req, res, next) => {
//   const host = req.hostname;
//   if (host.includes('kiosk')) {
//     res.sendFile(path.join(kioskPath, 'index.html'));
//   } else {
//     res.sendFile(path.join(feedbackPath, 'index.html'));
//     }
// });
// Main frontend
// const feedbackPath = path.join(__dirname, "..", "..", "eps-www-quasar-internal", "dist", "spa");
// const kioskPath = path.join(__dirname, "..", "..", "eps-kiosk-quasar", "dist", "spa");

// // 🚀 Serve static assets FIRST
// app.use("/", express.static(feedbackPath));
// app.use("/kiosk", express.static(kioskPath));

// // 🚀 History fallback for kiosk
// app.get("/kiosk/*", (req, res) => {
//   res.sendFile(path.join(kioskPath, "index.html"));
// });

// // 🚀 History fallback for main app
// app.get("/*", (req, res) => {
//   res.sendFile(path.join(feedbackPath, "index.html"));
// });

// One request that fails in a way nobody caught must not take every other user's session down with it: it is logged, and the
// server keeps serving. (pm2 still restarts the process if it ever does exit.)
process.on('unhandledRejection', (reason) => console.error('Unhandled promise rejection:', reason));
process.on('uncaughtException', (error) => console.error('Uncaught exception:', error));

// A restart (pm2 reload, a deploy) lets the requests being answered finish, closes the database pool, then exits.
let stopping = false;
const shutdown = (signal) => {
  if (stopping) return;
  stopping = true;
  console.log(`${signal} received: closing down.`);
  const force = setTimeout(() => process.exit(0), 10000);
  force.unref();
  io.close();
  server.close(() => sequelize.close().finally(() => process.exit(0)));
};
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));

// Start server
server.listen(process.env.PORT, () => {
  console.log(`Server is running on http://localhost:${process.env.PORT}`);
});
