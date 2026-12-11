// A few seconds of memory for "who is this account, and may it still sign in".
//
// Every request that carries a login token re-reads the account (is it still active? was it signed out? did its role change?), so that
// a disabled account is shut out on its very next request. With dozens of screens polling at once that is one database query per
// request, for an answer that almost never changes. This keeps the answer for a few seconds, and the User model clears it the moment
// the account is saved, disabled, signed out or its role changes (see models/user.js), so a change still takes effect at once on this
// server. The short life is the safety net for a change made some other way (for example straight in the database).
const TTL_MS = parseInt(process.env.AUTH_CACHE_MS || '5000', 10);
const MAX_ENTRIES = 5000;

const entries = new Map(); // id -> { value, expires }

exports.get = (id) => {
    if (TTL_MS <= 0) return null;
    const hit = entries.get(id);
    if (!hit) return null;
    if (hit.expires < Date.now()) { entries.delete(id); return null; }
    return hit.value;
};

exports.set = (id, value) => {
    if (TTL_MS <= 0) return;
    if (entries.size >= MAX_ENTRIES) entries.delete(entries.keys().next().value); // the oldest goes first
    entries.set(id, { value, expires: Date.now() + TTL_MS });
};

// one account (it was saved), or all of them (a bulk update or delete does not say which rows it touched)
exports.clear = (id) => { if (id === undefined) entries.clear(); else entries.delete(id); };
