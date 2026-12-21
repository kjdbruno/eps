// The name of the place at a position, asked of OpenStreetMap's lookup (the same project the maps come from).
//
// Only the coordinates are sent: a plain fetch, never the `api` client, which would add the sign-in and the API key.
// Its terms ask for no more than one request a second and for answers to be kept, so both are done here.
import { reactive } from 'vue';

const URL = 'https://nominatim.openstreetmap.org/reverse';
const GAP_MS = 1100;
const RETRY_MS = 60000;

const places = reactive(new Map());   // "lat,lon" (about 11 m) -> { place, area } | { failed: time }
const asked = new Set();
let queue = Promise.resolve();

const keyOf = (latitude, longitude) => `${Number(latitude).toFixed(4)},${Number(longitude).toFixed(4)}`;

// "Governor Luna Street" + "Barangay IV, Sagayad, San Fernando"
const read = (answer) => {
    const a = answer?.address || {};
    const parts = [answer?.name, a.road, a.neighbourhood, a.quarter, a.village, a.suburb, a.city || a.town || a.municipality]
        .filter((part, i, all) => part && all.indexOf(part) === i);
    return parts.length ? { place: parts[0], area: parts.slice(1).join(', ') } : null;
};

const ask = async (key) => {
    const [lat, lon] = key.split(',');
    try {
        const query = new URLSearchParams({ format: 'jsonv2', zoom: '18', addressdetails: '1', 'accept-language': 'en', lat, lon });
        const res = await fetch(`${URL}?${query}`, { credentials: 'omit', signal: AbortSignal.timeout(8000) });
        const found = res.ok ? read(await res.json()) : null;
        places.set(key, found || { failed: Date.now() });
    } catch {
        places.set(key, { failed: Date.now() });
    }
    asked.delete(key);
};

/**
 * What is known about a position: `{ place, area }` once found, `{ failed }` when the lookup did not answer, and
 * null while it is being asked. Call it from a computed: the answer arriving re-runs it.
 */
export const placeAt = (latitude, longitude) => {
    const key = keyOf(latitude, longitude);
    const known = places.get(key);
    const stale = !known || (known.failed && Date.now() - known.failed > RETRY_MS);
    if (stale && !asked.has(key)) {
        asked.add(key);
        queue = queue.then(() => ask(key)).then(() => new Promise((done) => { setTimeout(done, GAP_MS); }));
    }
    return known || null;
};
