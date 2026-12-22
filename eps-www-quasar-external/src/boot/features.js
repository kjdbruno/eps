import { boot } from 'quasar/wrappers';
import { watch } from 'vue';
import { socket } from 'src/boot/socket';
import { useFeaturesStore } from 'src/stores/features-store';
import { useAuthStore } from 'src/stores/auth-store';

// Which page belongs to which switch (see the store). A page of a part that is switched off is not opened: the person is sent
// to the front page.
const OFF_PAGES = [
  { feature: 'feedback', match: (p) => p.startsWith('/file-complaint') || p.startsWith('/home/complaint') },
  { feature: 'discussion', match: (p) => p.includes('/discussion') },
  { feature: 'survey', match: (p) => p.includes('/poll') },
];

export const pageIsOff = (path, features) => OFF_PAGES.some(p => p.match(path) && !features.on(p.feature));

export default boot(({ router, store }) => {
  const features = useFeaturesStore(store);
  const auth = useAuthStore(store);

  const leaveIfOff = () => {
    const path = router.currentRoute.value.path;
    // what was sent stays readable: a signed-in citizen keeps their own feedback list
    if (path.startsWith('/home/complaint') && auth.isAuthenticated) return;
    if (pageIsOff(path, features)) router.replace(auth.isAuthenticated ? '/home' : '/');
  };

  features.load().then(leaveIfOff);
  watch(() => features.flags, leaveIfOff, { deep: true });

  socket.on('data:changed', (event) => {
    if (event?.module === 'feature') features.load();
  });
  socket.on('connect', () => features.load());
  setInterval(() => features.load(), 60 * 1000);
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') features.load();
  });
});
