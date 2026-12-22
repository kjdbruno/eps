import { defineStore } from 'pinia';
import { api } from 'src/boot/axios';

// The parts of the system the Superadmin can switch off (Preference > Features in the staff app): 'feedback', 'discussion',
// 'survey' are shown here. Everything is on until the server says otherwise, so a portal that cannot reach it shows what it
// always showed. Read when the page opens, every minute, when the tab comes back to the front, and when the server says a
// feature changed (see boot/features.js).
export const useFeaturesStore = defineStore('features', {
  state: () => ({ flags: {} }),
  getters: {
    on: (state) => (key) => state.flags[key] !== false,
  },
  actions: {
    async load() {
      try {
        const { data } = await api.get('/features');
        const next = {};
        for (const [key, value] of Object.entries(data?.data || {})) if (typeof value === 'boolean') next[key] = value;
        this.flags = next;
      } catch (error) {
        // no network, or a server from before the switches: what is known stays
      }
    },
  },
});
