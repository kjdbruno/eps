<template>
    <transition name="sb">
        <div v-if="first" class="sb" role="alert">
            <div class="sb-head">
                <span class="sb-dot" />
                <span class="sb-label">Emergency SOS</span>
                <span class="sb-ago">{{ AgoLabel(first.createdAt) }}</span>
                <q-space />
                <span v-if="waiting.length > 1" class="sb-more">+{{ waiting.length - 1 }} waiting</span>
                <q-btn
                    v-if="sos.alarmOn" flat round dense size="sm" :icon="sos.muted ? 'bi-volume-mute-fill' : 'bi-volume-up-fill'"
                    :aria-label="sos.muted ? 'Turn the alarm sound on' : 'Mute the alarm sound'" @click="sos.setMuted(!sos.muted)"
                />
            </div>

            <div class="sb-body">
                <div class="sb-face" :style="{ background: kind.bg, color: kind.color }"><q-icon :name="kind.icon" size="26px" /></div>
                <div class="sb-text">
                    <div class="sb-who">
                        <span class="sb-name">{{ first.citizen.name }}</span>
                        <span class="sb-kind" :style="{ background: kind.bg, color: kind.ink }">{{ kind.label }}</span>
                    </div>
                    <div class="sb-where">
                        <q-icon name="bi-geo-alt-fill" size="15px" class="sb-pin" />
                        <div class="sb-where-text">
                            <div class="sb-place">{{ where.place }}</div>
                            <div v-if="where.area" class="sb-area">{{ where.area }}</div>
                        </div>
                    </div>
                </div>
                <q-btn unelevated no-caps color="negative" icon-right="bi-arrow-right" label="Open" class="sb-open" @click="openIt" />
            </div>

            <div v-if="sos.alarmOn && !sos.muted && !sos.canPlay" class="sb-hint">Click anywhere to turn the alarm sound on.</div>
        </div>
    </transition>
</template>

<script setup>
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useSosStore } from 'src/stores/sos-store';
import { AgoLabel } from 'src/utils/timeago';
import { sosKind } from 'src/utils/sosKinds';
import { placeAt } from 'src/utils/placeName';

const sos = useSosStore();
const route = useRoute();
const router = useRouter();
// not needed on the SOS page itself, unless a window covers it and somebody else is waiting
const waiting = computed(() => {
    if (route.name !== 'sos') return sos.open;
    return sos.viewing ? sos.open.filter(a => a.id !== sos.viewing) : [];
});
// the one that has waited longest
const first = computed(() => waiting.value[waiting.value.length - 1]);
const kind = computed(() => sosKind(first.value?.kind));
// the name of where the phone is; the coordinates when the name cannot be had
const where = computed(() => {
    const a = first.value;
    if (!a || a.latitude === null) return { place: 'No position received yet', area: 'Call them to ask where they are' };
    const coords = `${a.latitude.toFixed(5)}, ${a.longitude.toFixed(5)}`;
    const found = placeAt(a.latitude, a.longitude);
    if (!found) return { place: 'Finding the place…', area: coords };
    return found.failed ? { place: coords, area: 'The name of the place could not be found' } : found;
});
const openIt = () => {
    if (route.name === 'sos') sos.wanted = first.value.id;
    else router.push('/sos');
};
</script>

<style scoped>
.sb { position: fixed; z-index: 9000; top: 8px; left: 50%; transform: translateX(-50%); width: min(520px, calc(100vw - 24px)); border-radius: 18px; background: #fff; color: #1D2940; border: 2px solid #C10015; overflow: hidden; box-shadow: 0 16px 40px rgba(16, 24, 40, .28); animation: sb-pulse 1.4s ease-in-out infinite; }
.sb-head { display: flex; align-items: center; gap: 8px; min-height: 36px; padding: 3px 8px 3px 14px; background: #C10015; color: #fff; }
.sb-dot { width: 9px; height: 9px; border-radius: 50%; background: #fff; animation: sb-blink 1s ease-in-out infinite; }
.sb-label { font-size: 12px; font-weight: 800; letter-spacing: .12em; text-transform: uppercase; }
.sb-ago { font-size: 12px; opacity: .85; }
.sb-more { font-size: 11px; font-weight: 800; padding: 2px 9px; border-radius: 99px; background: rgba(255, 255, 255, .2); }
.sb-body { display: flex; align-items: center; gap: 12px; padding: 12px 12px 12px 14px; }
.sb-face { flex: none; width: 50px; height: 50px; border-radius: 16px; display: grid; place-items: center; }
.sb-text { flex: 1 1 auto; min-width: 0; }
.sb-who { display: flex; align-items: center; flex-wrap: wrap; gap: 4px 8px; }
.sb-name { font-size: 17px; font-weight: 800; line-height: 1.25; overflow-wrap: anywhere; }
.sb-kind { font-size: 11px; font-weight: 800; padding: 2px 9px; border-radius: 99px; }
.sb-where { display: flex; gap: 6px; margin-top: 5px; }
.sb-pin { flex: none; margin-top: 2px; color: #C10015; }
.sb-where-text { min-width: 0; line-height: 1.3; }
.sb-place { font-size: 13.5px; font-weight: 700; overflow-wrap: anywhere; }
.sb-area { font-size: 12px; color: #6B7A99; overflow-wrap: anywhere; }
.sb-open { flex: none; border-radius: 12px; font-weight: 800; padding: 0 18px; min-height: 42px; }
.sb-hint { font-size: 11.5px; text-align: center; padding: 6px 12px; background: #FDECEE; color: #C10015; font-weight: 600; }
@keyframes sb-pulse { 50% { box-shadow: 0 16px 40px rgba(16, 24, 40, .28), 0 0 0 8px rgba(193, 0, 21, .22); } }
@keyframes sb-blink { 50% { opacity: .25; } }
.sb-enter-active, .sb-leave-active { transition: opacity .2s, margin-top .2s; }
.sb-enter-from, .sb-leave-to { opacity: 0; margin-top: -20px; }
@media (prefers-reduced-motion: reduce) { .sb, .sb-dot { animation: none; } }
</style>
