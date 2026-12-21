<template>
    <div ref="mapEl" class="sm-map"></div>
</template>

<script setup>
// The live map of the SOS page. Unlike LocationMap (a still picture of a few pins) it is updated while it is looked
// at, so it only moves when another alert is chosen or the chosen one walks out of view.
import { ref, onMounted, onBeforeUnmount, watch, nextTick } from 'vue';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';

const props = defineProps({
    alerts: { type: Array, default: () => [] },     // [{ id, latitude, longitude, status, citizen }]
    selected: { type: Object, default: null },      // one of them (or a closed one from the history)
    trail: { type: Array, default: () => [] },      // [{ latitude, longitude }] of the selected one, oldest first
});
const emit = defineEmits(['select']);

// San Fernando City, La Union
const CITY = [16.6159, 120.3209];

const mapEl = ref(null);
let map = null;
let layer = null;
let observer = null;
let shownId = null; // the alert the view was last set on

const placed = (a) => a && a.latitude !== null && a.longitude !== null;

const draw = () => {
    if (!map) return;
    layer.clearLayers();
    const chosen = props.selected;

    if (placed(chosen)) {
        if (props.trail.length > 1) {
            L.polyline(props.trail.map(p => [p.latitude, p.longitude]), { color: '#C10015', weight: 3, opacity: .55, dashArray: '6 6' }).addTo(layer);
        }
        if (chosen.accuracy) {
            L.circle([chosen.latitude, chosen.longitude], { radius: chosen.accuracy, color: '#C10015', weight: 1, fillOpacity: .08 }).addTo(layer);
        }
    }

    const all = chosen && !props.alerts.some(a => a.id === chosen.id) ? [...props.alerts, chosen] : props.alerts;
    all.filter(placed).forEach(a => {
        const icon = L.divIcon({
            className: '',
            html: `<span class="sos-pin sos-pin--${a.status}${chosen?.id === a.id ? ' sos-pin--chosen' : ''}"></span>`,
            iconSize: [22, 22],
            iconAnchor: [11, 11],
        });
        L.marker([a.latitude, a.longitude], { icon, keyboard: true, title: a.citizen?.name || 'SOS', zIndexOffset: chosen?.id === a.id ? 500 : 0 })
            .on('click', () => emit('select', a.id))
            .addTo(layer);
    });
};

const follow = () => {
    if (!map || !placed(props.selected)) return;
    const at = [props.selected.latitude, props.selected.longitude];
    if (shownId !== props.selected.id) {
        shownId = props.selected.id;
        map.setView(at, 17);
    } else if (!map.getBounds().pad(-0.15).contains(at)) {
        map.panTo(at);
    }
};

onMounted(async () => {
    await nextTick();
    map = L.map(mapEl.value).setView(CITY, 13);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
        maxZoom: 19,
        attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
    }).addTo(map);
    layer = L.layerGroup().addTo(map);
    observer = new ResizeObserver(() => map && map.invalidateSize());
    observer.observe(mapEl.value);
    draw();
    follow();
});

onBeforeUnmount(() => {
    observer?.disconnect();
    if (map) { map.remove(); map = null; }
});

watch(() => [props.alerts, props.selected, props.trail], () => { draw(); follow(); }, { deep: true });
</script>

<style scoped>
.sm-map { width: 100%; height: 100%; min-height: 320px; border-radius: 14px; overflow: hidden; z-index: 0; }
</style>

<style>
/* Leaflet builds the pins itself, so these cannot be scoped */
.sos-pin { display: block; width: 22px; height: 22px; box-sizing: border-box; border-radius: 50%; border: 3px solid #fff; box-shadow: 0 2px 8px rgba(0, 0, 0, .4); background: #8A8F99; }
.sos-pin--open { background: #C10015; animation: sos-pin-ring 1.4s ease-out infinite; }
.sos-pin--acknowledged { background: #E08600; }
.sos-pin--chosen { transform: scale(1.3); }
@keyframes sos-pin-ring {
    0% { box-shadow: 0 0 0 0 rgba(193, 0, 21, .55); }
    100% { box-shadow: 0 0 0 18px rgba(193, 0, 21, 0); }
}
@media (prefers-reduced-motion: reduce) { .sos-pin--open { animation: none; } }
</style>
