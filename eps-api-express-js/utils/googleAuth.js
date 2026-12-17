const { OAuth2Client } = require('google-auth-library');

// "Continue with Google" (mobile app): checks the ID token the phone got from Google. GOOGLE_CLIENT_IDS is the
// comma-separated list of OAuth client ids the tokens may be issued for (the app sends the WEB client id as its
// serverClientId, so that is the one that matters). Not set = the feature is off and the endpoints say so.
const client = new OAuth2Client();

const audiences = () => (process.env.GOOGLE_CLIENT_IDS || '').split(',').map((s) => s.trim()).filter(Boolean);

exports.isConfigured = () => audiences().length > 0;

class GoogleTokenError extends Error {
    constructor(code, message) {
        super(message);
        this.code = code;
    }
}
exports.GoogleTokenError = GoogleTokenError;

// -> { sub, email, firstname, lastname }. Throws GoogleTokenError:
//   'invalid'    the token is not a valid, current Google token for this app
//   'unverified' Google has not verified the email on that account
//   'unreachable' Google's signing keys could not be fetched (the server's own internet / TLS problem)
exports.verifyGoogleToken = async (idToken) => {
    let payload;
    try {
        const ticket = await client.verifyIdToken({ idToken, audience: audiences() });
        payload = ticket.getPayload();
    } catch (error) {
        const m = String(error && error.message);
        // "No pem found" is what a token with an unknown key id gets, but it is ALSO what happens when the keys never arrived
        // (a firewall's login page, an error page...): the answer was not the key list. Tell those two apart.
        if (/No pem found/i.test(m)) {
            let keysOk = false;
            try {
                const { certs } = await client.getFederatedSignonCertsAsync();
                keysOk = !!certs && typeof certs === 'object' && Object.keys(certs).length > 0;
            } catch (e) {
                keysOk = false;
            }
            if (!keysOk) throw new GoogleTokenError('unreachable', `Google's signing keys could not be read (${m})`);
        }
        if (/Wrong recipient|Invalid token|Token used too late|Wrong number of segments|No pem found|Can't parse token|invalid_token|expired|signature/i.test(m)) {
            throw new GoogleTokenError('invalid', m);
        }
        throw new GoogleTokenError('unreachable', m);
    }
    if (!payload || !payload.sub || !payload.email) throw new GoogleTokenError('invalid', 'The token has no account in it.');
    if (payload.email_verified !== true) throw new GoogleTokenError('unverified', 'Google has not verified this email.');
    return {
        sub: String(payload.sub),
        email: String(payload.email).trim().toLowerCase(),
        firstname: String(payload.given_name || '').trim(),
        lastname: String(payload.family_name || '').trim(),
    };
};
