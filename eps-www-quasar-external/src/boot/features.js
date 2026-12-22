import { boot } from 'quasar/wrappers';
import { socket } from 'src/boot/socket';
import { useFeaturesStore } from 'src/stores/features-store';

// Keeps what the Superadmin switched off (Preference > Features in the staff app) up to date: read when the portal opens, when
// the server says a feature changed, when the connection comes back, when the tab returns to the front and every minute. The
// pages show a read-only banner (components/FeatureBanner.vue) while their part is off: everything can be read, nothing new added.
export default boot(({ store }) => {
  const features = useFeaturesStore(store);

  features.load();
  socket.on('data:changed', (event) => {
    if (event?.module === 'feature') features.load();
  });
  socket.on('connect', () => features.load());
  setInterval(() => features.load(), 60 * 1000);
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') features.load();
  });
});
