// Text messages through the Smart Messaging Suite (PLDT / Smart).
//
//   send(number, text)   true when the gateway took the message, false in every other case (not set up, not a mobile number,
//                        limit reached, refused, unreachable). It never throws: the caller sends an email instead.
//
// Settings (.env): SMS_API_ID, SMS_API_KEY, and SMS_API_URL only if the address changes. Without the first two no text is sent.
const DEFAULT_URL = 'https://messagingsuite.smart.com.ph/cgphttp/servlet/sendmsg';
const TIMEOUT_MS = 8000;

// every text costs money and lands on somebody's phone, so one number gets one a minute and five a day, whoever asks
const GAP_MS = 60e3;
const DAY_MS = 86400e3;
const PER_DAY = 5;
const sentAt = new Map(); // number -> when its texts of the last 24 hours went out

const isConfigured = () => !!(process.env.SMS_API_ID && process.env.SMS_API_KEY);

// 09171234567, 9171234567 and 639171234567 are the same phone: 639171234567. null when it is not a Philippine mobile.
const normalizeMobile = (raw) => {
    const match = String(raw || '').replace(/\D/g, '').match(/^(?:63|0)?(9\d{9})$/);
    return match ? `63${match[1]}` : null;
};

const sameMobile = (a, b) => !!normalizeMobile(a) && normalizeMobile(a) === normalizeMobile(b);

// what the citizen is shown: 0917•••4567
const maskMobile = (raw) => {
    const number = normalizeMobile(raw);
    return number ? `0${number.slice(2, 5)}•••${number.slice(-4)}` : '';
};

const takeTurn = (number) => {
    const now = Date.now();
    const recent = (sentAt.get(number) || []).filter((t) => now - t < DAY_MS);
    const ok = recent.length < PER_DAY && !(recent.length && now - recent[recent.length - 1] < GAP_MS);
    if (ok) recent.push(now);
    sentAt.set(number, recent);
    return ok;
};

const send = async (to, text) => {
    const number = normalizeMobile(to);
    if (!isConfigured() || !number || !takeTurn(number)) return false;
    try {
        const response = await fetch(process.env.SMS_API_URL || DEFAULT_URL, {
            method: 'POST',
            headers: {
                Accept: 'text/plain',
                'X-MEMS-API-ID': process.env.SMS_API_ID,
                'X-MEMS-API-KEY': process.env.SMS_API_KEY,
                'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: new URLSearchParams({ destination: number, text }),
            redirect: 'error', // the keys go to the address above and nowhere else
            signal: AbortSignal.timeout(TIMEOUT_MS),
        });
        // a message the gateway took is answered "0 001 OK Message-ID: ...". Anything else counts as not sent, also a 200 (a
        // firewall or proxy page), so that the email goes out instead
        const reply = (await response.text()).trim();
        const ok = response.ok && /^0\s+\d+\s+OK\b/i.test(reply);
        // long runs of digits are hidden: the reply may repeat the number
        const shown = reply.replace(/\d{7,}/g, '…').replace(/\s+/g, ' ').slice(0, 200);
        console[ok ? 'log' : 'error'](`[sms] ${ok ? 'sent' : 'refused'} (number ending ${number.slice(-4)}), HTTP ${response.status}: ${shown}`);
        return ok;
    } catch (error) {
        console.error(`[sms] not sent (number ending ${number.slice(-4)}): ${(error.cause && error.cause.code) || error.message}`);
        return false;
    }
};

module.exports = { send, isConfigured, normalizeMobile, sameMobile, maskMobile };
