import { defineStore } from 'pinia';
import { api } from 'src/boot/axios';
import { socket } from 'src/boot/socket';

// What the Superadmin has switched off (Preference > Features). A feature that is off is read-only for everybody but the
// Superadmin: it can be read, nothing new can be added or changed. The server refuses the writes; this store is what the
// banner (components/FeatureBar.vue) reads (SOS is left out: the dispatcher still answers an alert that is open). Kept up to date over the live connection and, in case that is down, every minute.
const LABELS = {
    sos: 'SOS', csm: 'CSM', feedback: 'Feedback', discussion: 'Discussion',
    survey: 'Survey', announcement: 'Announcement', directory: 'Directory',
};
const POLL_MS = 60 * 1000;
let timer = null;
let onChange = null;

export const useFeaturesStore = defineStore('features', {
    state: () => ({ flags: {}, loaded: false }),
    getters: {
        on: (state) => (key) => state.flags[key] !== false,
        off: (state) => Object.keys(LABELS).filter(key => key !== 'sos' && state.flags[key] === false).map(key => ({ key, label: LABELS[key] })),
    },
    actions: {
        async load() {
            try {
                const { data } = await api.get('/features');
                this.flags = data?.data || {};
                this.loaded = true;
            } catch { /* keep what was known */ }
        },
        start() {
            this.load();
            if (!onChange) {
                onChange = (event) => { if (event?.module === 'feature') this.load(); };
                socket.on('data:changed', onChange);
                socket.on('connect', () => this.load());
            }
            if (!timer) timer = setInterval(() => this.load(), POLL_MS);
        },
        stop() {
            if (timer) { clearInterval(timer); timer = null; }
            if (onChange) { socket.off('data:changed', onChange); onChange = null; }
        },
    },
});
