// The SOS alarm, made by the browser itself (no sound file). A browser only lets a page make sound after the person has
// clicked or typed on it once: unlock() is called on the first of those, and ready() says whether that has happened.

let context = null;

const audio = () => {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return null;
    if (!context) context = new Ctx();
    return context;
};

export const soundReady = () => context?.state === 'running';

export const unlockSound = async () => {
    const ctx = audio();
    if (!ctx) return false;
    if (ctx.state !== 'running') {
        try { await ctx.resume(); } catch { /* still waiting for a click */ }
    }
    return ctx.state === 'running';
};

// two rising two-tone sweeps, about a second
export const playAlarm = () => {
    if (!soundReady()) return;
    const start = context.currentTime;
    [0, 0.45].forEach((offset) => {
        const tone = context.createOscillator();
        const volume = context.createGain();
        tone.type = 'square';
        tone.frequency.setValueAtTime(740, start + offset);
        tone.frequency.linearRampToValueAtTime(1180, start + offset + 0.35);
        volume.gain.setValueAtTime(0.0001, start + offset);
        volume.gain.exponentialRampToValueAtTime(0.25, start + offset + 0.03);
        volume.gain.exponentialRampToValueAtTime(0.0001, start + offset + 0.4);
        tone.connect(volume).connect(context.destination);
        tone.start(start + offset);
        tone.stop(start + offset + 0.42);
    });
};
