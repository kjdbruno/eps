import { defineStore } from 'pinia';
import { api } from 'src/boot/axios';
import { socket } from 'src/boot/socket';
import { playAlarm, soundReady, unlockSound } from 'src/utils/sosSound';

// The SOS alerts that are still open, watched from every page for those who answer them: told of a change over the live
// connection, and asked again every few seconds in case that connection is down.
const POLL_MS = 10000;
const ALARM_MS = 3000;
const MUTE_KEY = 'eps_sos_muted';

let pollTimer = null;
let alarmTimer = null;
let onChange = null;
let onGesture = null;

export const useSosStore = defineStore('sos', {
    state: () => ({
        alerts: [],          // open and acknowledged, the unanswered first
        loaded: false,
        failed: false,       // the last load did not reach the server
        alarmOn: false,      // this account is one that is called (not a read-only one)
        muted: localStorage.getItem(MUTE_KEY) === '1',
        canPlay: false,      // the browser lets the page make sound
        changes: 0,          // goes up on every change told by the server, for the open page
        viewing: null,       // the alert open in a window on the SOS page
        wanted: null,        // the alert the banner asks the SOS page to open
    }),
    getters: {
        open: (state) => state.alerts.filter(a => a.status === 'open'),
        openCount() { return this.open.length; },
    },
    actions: {
        async load() {
            try {
                const { data } = await api.get('/sos', { params: { view: 'active' } });
                this.alerts = data.data || [];
                this.loaded = true;
                this.failed = false;
            } catch (error) {
                this.failed = true;
                console.error('Could not load the SOS alerts:', error);
            }
            this.sound();
        },
        start({ alarm }) {
            this.stop();
            this.alarmOn = alarm;
            onChange = () => { this.changes++; this.load(); };
            socket.on('sos:changed', onChange);
            socket.io.on('reconnect', onChange);
            onGesture = async () => {
                this.canPlay = await unlockSound();
                if (this.canPlay) this.forgetGesture();
                this.sound();
            };
            if (alarm) {
                window.addEventListener('pointerdown', onGesture);
                window.addEventListener('keydown', onGesture);
                this.canPlay = soundReady();
                onGesture();
            }
            pollTimer = setInterval(() => this.load(), POLL_MS);
            this.load();
        },
        stop() {
            if (onChange) {
                socket.off('sos:changed', onChange);
                socket.io.off('reconnect', onChange);
                onChange = null;
            }
            this.forgetGesture();
            clearInterval(pollTimer);
            clearInterval(alarmTimer);
            pollTimer = null;
            alarmTimer = null;
            this.alerts = [];
            this.loaded = false;
            this.alarmOn = false;
        },
        forgetGesture() {
            if (!onGesture) return;
            window.removeEventListener('pointerdown', onGesture);
            window.removeEventListener('keydown', onGesture);
        },
        // rings for as long as an SOS has not been answered
        sound() {
            const ringing = this.alarmOn && !this.muted && this.openCount > 0;
            if (ringing && !alarmTimer) {
                playAlarm();
                alarmTimer = setInterval(playAlarm, ALARM_MS);
            } else if (!ringing && alarmTimer) {
                clearInterval(alarmTimer);
                alarmTimer = null;
            }
        },
        setMuted(muted) {
            this.muted = muted;
            localStorage.setItem(MUTE_KEY, muted ? '1' : '0');
            this.sound();
        },
        async testSound() {
            this.canPlay = await unlockSound();
            playAlarm();
        },
        async acknowledge(id) {
            const { data } = await api.post(`/sos/${id}/acknowledge`);
            await this.load();
            return data.data;
        },
        async resolve(id, note) {
            const { data } = await api.post(`/sos/${id}/resolve`, { note: note || null });
            await this.load();
            return data.data;
        },
    },
});
