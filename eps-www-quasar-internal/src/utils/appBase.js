// Where the staff app lives and what it keeps in the browser.
//
// The staff app is served under /workspace/ of the same address as the citizen portal (nginx, see deploy/nginx). Two apps at one
// address share one browser storage, so everything this app keeps is named with a prefix and never meets the portal's:
//   TOKEN_KEY / USER_KEY   the signed-in staff member
//   the pinia stores       'staff:<store id>'   (see src/stores/index.js)
// And a picture of the app's own (public/ folder) is found under that path, not at the root of the address.
export const STORAGE_PREFIX = 'staff:';
export const TOKEN_KEY = `${STORAGE_PREFIX}token`;
export const USER_KEY = `${STORAGE_PREFIX}user`;

const BASE = (process.env.VUE_ROUTER_BASE || '/').replace(/\/+$/, '');
// '/animals/fox.svg' -> '/workspace/animals/fox.svg' (or unchanged when the app is at the root)
export const assetUrl = (path) => `${BASE}/${String(path || '').replace(/^\/+/, '')}`;
