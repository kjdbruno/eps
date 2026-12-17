// "Continue with Google" for the portal: Google's own sign-in button (Google Identity Services). It hands back an ID token, which
// the API checks (POST /api/citizen/google). The script is loaded once, only on the pages that show the button.
export const googleClientId = process.env.VUE_APP_GOOGLE_CLIENT_ID || '';

let loading = null;
// [lang]: the language of Google's button and window ('fil' or 'en'); it is fixed when the script is first loaded
export const loadGoogleIdentity = (lang = 'en') => {
    if (window.google?.accounts?.id) return Promise.resolve(window.google.accounts.id);
    if (!loading) {
        loading = new Promise((resolve, reject) => {
            const s = document.createElement('script');
            s.src = `https://accounts.google.com/gsi/client?hl=${lang === 'fil' ? 'fil' : 'en'}`;
            s.async = true;
            s.onload = () => (window.google?.accounts?.id ? resolve(window.google.accounts.id) : reject(new Error('Google sign-in did not start.')));
            s.onerror = () => { loading = null; reject(new Error('Google sign-in could not be loaded.')); };
            document.head.appendChild(s);
        });
    }
    return loading;
};
