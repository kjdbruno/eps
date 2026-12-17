import { createI18n } from 'vue-i18n';
import moment from 'moment';
import 'moment/locale/fil';
import { Quasar } from 'quasar';
import quasarEn from 'quasar/lang/en-US';
import quasarFil from 'quasar/lang/tl';
import en from './en';
import fil from './fil';

// The language of the citizen portal: English or Filipino, chosen with the switch in the header and remembered on this device.
// Every label is a key here (see en.js and fil.js: the two files have the same keys); a missing Filipino text falls back to English.
//
//   In a template:      {{ $t('nav.home') }}
//   In <script setup>:  const { t } = useI18n();  t('nav.home')        (inside a computed, it follows the language)
//   Outside a component (a store, a toast):  import { t } from 'src/i18n'
export const LOCALES = [
    { code: 'en', label: 'English', short: 'EN' },
    { code: 'fil', label: 'Filipino', short: 'FIL' },
];
const STORAGE_KEY = 'eps_lang';

// the saved choice; else the browser's language (Filipino/Tagalog -> fil); else English
const detect = () => {
    try {
        const saved = localStorage.getItem(STORAGE_KEY);
        if (saved && LOCALES.some(l => l.code === saved)) return saved;
    } catch (e) { /* storage blocked: fall through */ }
    const browser = String((typeof navigator !== 'undefined' && navigator.language) || 'en').toLowerCase();
    return /^(fil|tl)/.test(browser) ? 'fil' : 'en';
};

export const i18n = createI18n({
    legacy: false,
    locale: detect(),
    fallbackLocale: 'en',
    messages: { en, fil },
    missingWarn: false,
    fallbackWarn: false,
});

export const t = (...args) => i18n.global.t(...args);
export const currentLocale = () => i18n.global.locale.value;

// everything that is not a message: the date names, Quasar's own words (calendar, "OK", "Cancel"), the page language
const applyLocale = (code) => {
    moment.locale(code === 'fil' ? 'fil' : 'en');
    try { Quasar.lang.set(code === 'fil' ? quasarFil : quasarEn); } catch (e) { /* before Quasar is ready */ }
    if (typeof document !== 'undefined') document.documentElement.lang = code === 'fil' ? 'fil' : 'en';
};

export const setLocale = (code) => {
    if (!LOCALES.some(l => l.code === code)) return;
    i18n.global.locale.value = code;
    try { localStorage.setItem(STORAGE_KEY, code); } catch (e) { /* storage blocked: the choice lasts until the page is closed */ }
    applyLocale(code);
};

// The API answers in English. The messages a citizen is most likely to meet are known here, and shown in the chosen language; any other
// message is shown as the API wrote it. Keys are in en.js under "server".
const SERVER_MESSAGES = {
    'Invalid username or password.': 'server.invalidLogin',
    'Invalid email or password.': 'server.invalidLogin',
    'Too many login attempts. Please try again in a few minutes.': 'server.tooManyLogin',
    'Too many sign-in attempts from here. Please try again in a few minutes.': 'server.tooManyLogin',
    'Too many wrong attempts for this account. Please try again in a few minutes.': 'server.tooManyLogin',
    'Too many attempts. Please try again in a few minutes.': 'server.tooManyAttempts',
    'Too many registration attempts. Please try again later.': 'server.tooManyRegister',
    'Something went wrong on the server. Please try again.': 'server.serverError',
    'Server error.': 'server.serverError',
    'Your session has expired. Please log in again.': 'server.sessionExpired',
    'You do not have access to this feedback.': 'server.noAccessFeedback',
    'Current password is incorrect.': 'server.wrongCurrentPassword',
    'Google sign-in is not available right now. Please try again later or sign in with your email.': 'server.googleUnavailable',
    'Google sign-in could not be confirmed. Please try again.': 'google.failed',
    'Google has not verified the email of that account, so it cannot be used here.': 'server.googleUnverified',
};
// What the API writes in a citizen's notification tray is English. The sentences it is known to send are matched here and shown in the chosen
// language (the reference number, the office and the names stay as they are); a sentence not listed shows as the API wrote it. Keys: "notif" in en.js.
const NOTIFICATION_RULES = [
    [/^More time was needed on your feedback (\S+): the office has (\d+) more days to resolve it\.$/, 'notif.moreTime', (m) => ({ ref: m[1], n: m[2] })],
    [/^Your feedback (\S+) has been marked completed\.( Resolved within the target resolution time\.| Resolved past the target resolution time\.)?$/, 'notif.completed', (m) => ({ ref: m[1] }), (m) => (m[2] ? (m[2].includes('within') ? 'notif.onTime' : 'notif.late') : '')],
    [/^Your feedback (\S+) has been closed\.$/, 'notif.closed', (m) => ({ ref: m[1] })],
    [/^Your feedback (\S+) was reopened — it is being looked at again\.$/, 'notif.reopenedCancelled', (m) => ({ ref: m[1] })],
    [/^Your feedback (\S+) was reopened — it wasn't actually fully resolved\. We're on it\.$/, 'notif.reopenedUnresolved', (m) => ({ ref: m[1] })],
    [/^(.+) responded to your feedback (\S+)\.$/, 'notif.responded', (m) => ({ office: m[1], ref: m[2] })],
    [/^(.+) received your feedback (\S+)\.$/, 'notif.received', (m) => ({ office: m[1], ref: m[2] })],
    [/^New response on your feedback (\S+)\.$/, 'notif.newResponse', (m) => ({ ref: m[1] })],
    [/^(.+) completed its part of your feedback (\S+)\.$/, 'notif.officeDone', (m) => ({ office: m[1], ref: m[2] })],
    [/^New message from (.+?): "([\s\S]*)"$/, 'notif.newMessage', (m) => ({ name: m[1], preview: m[2] })],
];
export const notificationText = (content) => {
    const text = String(content || '');
    for (const [pattern, key, params, extraKey] of NOTIFICATION_RULES) {
        const m = text.match(pattern);
        if (!m) continue;
        const extra = extraKey ? extraKey(m) : '';
        return t(key, params(m)) + (extra ? ' ' + t(extra) : '');
    }
    return text;
};

// a status (open, closed, completed...) in the chosen language; one this app does not know is shown as it is
export const statusLabel = (status) => {
    const key = 'status.' + status;
    return status && i18n.global.te(key) ? t(key) : (status || '');
};
export const serverMessage = (message, fallbackKey = '') => {
    const key = SERVER_MESSAGES[String(message || '').trim()];
    if (key) return t(key);
    return message || (fallbackKey ? t(fallbackKey) : '');
};

applyLocale(detect());
