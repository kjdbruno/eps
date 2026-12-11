// Turns the HTML of a report into a PDF, with one headless Chrome that is kept for the next report (starting a Chrome costs
// 1-3 seconds and ~150 MB for every single PDF; this used to start, and in one place never stop, a fresh one each time).
//
//   - at most PDF_CONCURRENCY (2) PDFs are drawn at once; the rest wait their turn instead of starting a Chrome each
//   - the page can run no script and fetch nothing from anywhere (only data: pictures that are inside the HTML itself), so the HTML
//     that is drawn, which carries text typed by citizens and staff, can never read a file of this server or call another address
//   - a PDF that takes more than 45 seconds is given up on
//   - if Chrome ever crashes or is closed, the next report starts a new one
const fs = require('fs');
const puppeteer = require('puppeteer');

const MAX_CONCURRENT = parseInt(process.env.PDF_CONCURRENCY || '2', 10);
const TIMEOUT_MS = 45 * 1000;
const IDLE_CLOSE_MS = 5 * 60 * 1000; // Chrome is released after five idle minutes: it holds a lot of memory

// CHROME_PATH in .env wins; otherwise the usual places on Windows; otherwise the Chrome puppeteer downloaded for itself.
const chromePath = () => {
    if (process.env.CHROME_PATH) return process.env.CHROME_PATH;
    const known = [
        'C:/Program Files/Google/Chrome/Application/chrome.exe',
        'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
        '/usr/bin/google-chrome',
        '/usr/bin/chromium',
        '/usr/bin/chromium-browser',
    ];
    return known.find((p) => fs.existsSync(p)); // undefined: puppeteer looks in its own cache
};

let browserPromise = null;
let idleTimer = null;
let running = 0;
const waiting = [];

const getBrowser = () => {
    if (!browserPromise) {
        browserPromise = puppeteer.launch({
            headless: 'new',
            executablePath: chromePath(),
            args: ['--no-sandbox', '--disable-setuid-sandbox', '--disable-dev-shm-usage', '--disable-gpu', '--disable-extensions'],
        }).then((browser) => {
            browser.on('disconnected', () => { browserPromise = null; });
            return browser;
        }).catch((error) => {
            browserPromise = null;
            throw error;
        });
    }
    return browserPromise;
};

const closeWhenIdle = () => {
    clearTimeout(idleTimer);
    idleTimer = setTimeout(async () => {
        if (running || !browserPromise) return;
        const closing = browserPromise;
        browserPromise = null;
        try { (await closing).close(); } catch (e) { /* already gone */ }
    }, IDLE_CLOSE_MS);
    idleTimer.unref();
};

const turn = () => new Promise((resolve) => {
    if (running < MAX_CONCURRENT) { running++; resolve(); } else waiting.push(resolve);
});
const done = () => {
    const next = waiting.shift();
    if (next) next(); else running--;
};

/**
 * @param {string} html     the finished page
 * @param {object} options  puppeteer's page.pdf() options (format, margins, ...)
 * @returns {Promise<Buffer>}
 */
exports.renderPdf = async (html, options) => {
    await turn();
    let page;
    try {
        const browser = await getBrowser();
        page = await browser.newPage();
        page.setDefaultTimeout(TIMEOUT_MS);
        await page.setJavaScriptEnabled(false);
        await page.setRequestInterception(true);
        page.on('request', (request) => {
            const url = request.url();
            if (url.startsWith('data:') || url === 'about:blank') request.continue(); else request.abort();
        });
        await page.setContent(html, { waitUntil: 'load', timeout: TIMEOUT_MS });
        await page.emulateMediaType('print');
        return Buffer.from(await page.pdf(options));
    } finally {
        if (page) await page.close().catch(() => {});
        done();
        closeWhenIdle();
    }
};
