import { boot } from 'quasar/wrappers';
import { i18n, setLocale, currentLocale } from 'src/i18n';

// The portal speaks English or Filipino (see src/i18n/index.js). Installed first, so every other boot file and page can use it.
export default boot(({ app }) => {
    app.use(i18n);
    // Quasar installs its own default words (and the page language) after the i18n file is loaded, so apply the saved language again now
    setLocale(currentLocale());
});
