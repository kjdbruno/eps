<template>
    <div>
        <div class="sticky-header q-pb-md">
            <div class="rc-header pref-header" style="margin-bottom: 0;">
                <div>
                    <div class="rc-eyebrow">emergency dispatch &middot; SOS</div>
                    <div class="text-h5">{{ rangeLabel || '\u00a0' }}</div>
                </div>
                <!-- the same buttons and sizes as the period filter on the other pages -->
                <div class="row items-center q-gutter-sm sp-controls">
                    <div v-if="sos.alarmOn" class="sp-alarm-group">
                        <q-btn no-caps unelevated size="sm" class="sp-alarm-btn" :class="sos.muted ? 'sp-alarm-btn--muted' : 'sp-alarm-btn--sound'" :aria-pressed="!sos.muted" @click="sos.setMuted(!sos.muted)">
                            <q-icon :name="sos.muted ? 'bi-volume-mute-fill' : 'bi-volume-up-fill'" size="13px" class="q-mr-xs" />{{ sos.muted ? 'Alarm off' : 'Alarm on' }}
                            <q-tooltip>{{ sos.muted ? 'Turn the alarm sound on' : 'Mute the alarm sound' }}</q-tooltip>
                        </q-btn>
                        <q-btn no-caps unelevated size="sm" class="sp-alarm-btn" @click="sos.testSound()">
                            <q-icon name="bi-bell" size="12px" class="q-mr-xs" />Test
                            <q-tooltip>Play the alarm once</q-tooltip>
                        </q-btn>
                    </div>
                    <!-- kept together: on a narrow window they move under the alarm as one -->
                    <div class="row items-center no-wrap q-gutter-x-sm">
                        <div class="sp-year-group">
                            <q-btn flat dense round size="sm" icon="bi-chevron-left" aria-label="Previous year" @click="stepYear(-1)">
                                <q-tooltip>Previous year</q-tooltip>
                            </q-btn>
                            <div class="sp-year-value">{{ year }}</div>
                            <q-btn flat dense round size="sm" icon="bi-chevron-right" aria-label="Next year" :disable="year >= currentYear" @click="stepYear(1)">
                                <q-tooltip>Next year</q-tooltip>
                            </q-btn>
                        </div>
                        <div class="sp-period-group">
                            <q-btn v-for="p in PERIODS" :key="p.value" no-caps unelevated size="sm" :label="p.label" class="sp-period-btn" :class="period === p.value ? 'sp-period-btn--active' : ''" @click="setPeriod(p.value)" />
                        </div>
                        <q-btn flat dense round size="sm" icon="bi-arrow-clockwise" aria-label="Refresh" :loading="refreshing" @click="refresh">
                            <q-tooltip>Refresh</q-tooltip>
                        </q-btn>
                    </div>
                </div>
            </div>
        </div>

        <div class="rc-shell">
            <div class="rc-main">
                <div v-if="sos.failed" class="sp-note sp-note--bad q-mb-md">
                    <q-icon name="bi-wifi-off" size="22px" />
                    <div>The server cannot be reached, so new SOS alerts may not be showing. Check the connection.</div>
                </div>
                <div v-else-if="sos.alarmOn && !sos.muted && !sos.canPlay" class="sp-note q-mb-md">
                    <q-icon name="bi-volume-mute" size="22px" />
                    <div>The browser is holding the alarm sound back. Click anywhere on this page once to let it play.</div>
                </div>

                <div class="ov-title">right now</div>
                <div class="ov-attn-grid q-mb-lg">
                    <div class="ov-attn ov-attn--click" :class="sos.openCount ? 'ov-attn--on' : 'ov-attn--zero'" @click="filter = 'open'">
                        <q-icon name="bi-exclamation-octagon" size="20px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ sos.openCount }}</div>
                        <div class="ov-attn-label">Waiting for help</div>
                        <div class="ov-attn-sub">nobody has answered yet</div>
                    </div>
                    <div class="ov-attn ov-attn--click ov-attn--warn" :class="{ 'ov-attn--zero': !respondingCount }" @click="filter = 'acknowledged'">
                        <q-icon name="bi-headset" size="20px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ respondingCount }}</div>
                        <div class="ov-attn-label">Being responded to</div>
                        <div class="ov-attn-sub">answered, not yet closed</div>
                    </div>
                    <div class="ov-attn ov-attn--click ov-attn--info" :class="{ 'ov-attn--zero': !inPeriod.length }" @click="filter = 'all'">
                        <q-icon name="bi-calendar-check" size="20px" class="ov-attn-ico" />
                        <div class="ov-attn-value">{{ inPeriod.length }}</div>
                        <div class="ov-attn-label">SOS in this period</div>
                        <div class="ov-attn-sub">{{ countOf('resolved') }} closed &middot; {{ countOf('cancelled') }} cancelled</div>
                    </div>
                </div>

                <div class="ov-title">who needs help</div>
                <div v-if="!sos.alerts.length" class="ov-card q-mb-lg">
                    <EmptyState compact icon="bi-shield-check" title="Nobody is asking for help" hint="A new SOS shows here by itself and rings." />
                </div>
                <div v-else class="sp-cards q-mb-lg">
                    <article v-for="a in sos.alerts" :key="a.id" class="sp-card" :class="`sp-card--${a.status}`" @click="open(a.id)">
                        <header class="sp-card-top">
                            <span class="sp-beacon"><q-icon :name="a.status === 'open' ? 'bi-broadcast' : 'bi-headset'" size="22px" /></span>
                            <div class="col" style="min-width: 0;">
                                <div class="row items-center no-wrap q-gutter-x-sm">
                                    <div class="sp-card-name ellipsis">{{ a.citizen.name }}</div>
                                    <span class="sp-kind" :style="{ background: sosKind(a.kind).bg, color: sosKind(a.kind).ink }">
                                        <q-icon :name="sosKind(a.kind).icon" size="13px" />{{ sosKind(a.kind).label }}
                                    </span>
                                </div>
                                <div class="sp-card-id">SOS #{{ a.id }} &middot; raised {{ clock(a.createdAt) }}</div>
                            </div>
                            <div class="sp-timer">
                                <div class="sp-timer-value">{{ elapsed(a.status === 'open' ? a.createdAt : a.acknowledgedAt) }}</div>
                                <div class="sp-timer-label">{{ WORDS[a.status] }}</div>
                            </div>
                        </header>

                        <div class="sp-facts">
                            <div class="sp-fact">
                                <q-icon name="bi-telephone" size="18px" />
                                <div><span>number</span><b>{{ a.citizen.phoneNo || 'none on the account' }}</b></div>
                            </div>
                            <div class="sp-fact" :class="{ 'sp-fact--bad': a.latitude === null || isStale(a) }">
                                <q-icon name="bi-geo-alt" size="18px" />
                                <div><span>position</span><b>{{ positionWords(a) }}</b></div>
                            </div>
                            <div class="sp-fact">
                                <q-icon name="bi-person-check" size="18px" />
                                <div><span>answered by</span><b>{{ a.acknowledgedBy || 'nobody yet' }}</b></div>
                            </div>
                        </div>

                        <footer class="sp-card-actions" @click.stop>
                            <button type="button" class="sp-act sp-act--more" @click="open(a.id)">
                                Open details<q-icon name="bi-arrow-right" size="14px" />
                            </button>
                            <q-space />
                            <a v-if="a.citizen.phoneNo" class="sp-act sp-act--call" :href="`tel:${a.citizen.phoneNo}`" :aria-label="`Call ${a.citizen.name}`">
                                <span class="sp-act-ico"><q-icon name="bi-telephone-fill" size="14px" /></span>Call
                            </a>
                            <template v-if="sos.alarmOn">
                                <button v-if="a.status === 'open'" type="button" class="sp-act sp-act--respond" :disabled="busyId === a.id" @click="acknowledge(a.id)">
                                    <span class="sp-act-ico"><q-spinner v-if="busyId === a.id" size="16px" /><q-icon v-else name="bi-headset" size="16px" /></span>I am responding
                                </button>
                                <button v-else type="button" class="sp-act sp-act--close" @click="askClose(a.id)">
                                    <span class="sp-act-ico"><q-icon name="bi-check-lg" size="17px" /></span>Close this SOS
                                </button>
                            </template>
                        </footer>
                    </article>
                </div>

                <div class="ov-card">
                    <div class="ov-card-head">
                        <div class="ov-card-title"><q-icon name="bi-geo-alt" size="15px" class="q-mr-xs" />live map</div>
                        <div class="ov-card-note">{{ focused ? `showing ${focused.citizen.name}` : 'positions appear here as phones send them' }}</div>
                    </div>
                    <div class="sp-mapbox">
                        <SosMap :alerts="sos.alerts" :selected="focused" :trail="mapTrail" @select="open" />
                    </div>
                </div>

                <SosAnalytics ref="analytics" class="q-mt-lg" :period="period" :year="year" />
            </div>

            <PreferenceRail
                title="alerts" :shown="filtered.length" :total="all.length" :show-add="false"
                v-model:search="search" placeholder="Search name, number or SOS #..."
                :filters="STATUS_FILTERS" v-model:filter="filter"
                :loading="!sos.loaded && !sos.failed" icon="bi-shield-check"
                empty-title="No SOS alerts" empty-hint="Alerts from citizens are listed here."
            >
                <div
                    v-for="a in filtered" :key="a.id" class="rc-item rc-item--click"
                    :style="{ borderLeftColor: EDGES[a.status] }" @click="open(a.id)"
                >
                    <div class="row items-center justify-between no-wrap">
                        <div class="text-caption text-weight-bold text-uppercase ellipsis">{{ a.citizen.name }}</div>
                        <span class="rc-pill q-ml-xs" :class="PILLS[a.status]">{{ WORDS[a.status] }}</span>
                    </div>
                    <div class="text-caption text-grey q-mt-xs ellipsis">SOS #{{ a.id }}<template v-if="a.kind"> &middot; {{ a.kind.label }}</template> &middot; {{ a.citizen.phoneNo || 'no number' }} &middot; {{ since(a.createdAt) }}</div>
                </div>
            </PreferenceRail>
        </div>

        <PreferenceDialog
            v-model="dialog" eyebrow="emergency dispatch" :title="current ? `SOS #${current.id}` : 'SOS'"
            :pages="pages" :page="page" :info="PAGE_INFO[page]" is-edit readonly
            @go="page = $event" @step="step"
        >
            <template #readonly-rail>
                <RecordTrail
                    v-if="current" module="sos" :entity-id="current.id" :items="trailItems" icon="bi-exclamation-octagon"
                    :headline="current.citizen.name" :subline="current.citizen.phoneNo || 'No number on the account'"
                    :status="{ label: WORDS[current.status], tone: TONES[current.status] }" :facts="trailFacts"
                    :show-link="canAct && page !== 'manage'" link-text="Answer or close in" @manage="page = 'manage'"
                />
            </template>

            <template #foot-action>
                <q-btn
                    v-if="closing && page === 'manage' && current" unelevated no-caps
                    class="sp-shut" :loading="busyId === current.id" @click="resolve"
                >
                    <span class="sp-shut-ico"><q-icon name="bi-check-lg" size="17px" /></span>
                    <span class="sp-shut-word">Close</span>
                </q-btn>
            </template>

            <template v-if="page === 'overview' && current">
                <div class="rc-block">
                    <div class="rc-block-title">call them</div>
                    <div class="sp-contact">
                        <div class="sp-who">
                            <span class="sp-avatar">{{ initials }}</span>
                            <div>
                                <div class="sp-cap">mobile number</div>
                                <div class="sp-phone">{{ current.citizen.phoneNo || 'None on the account' }}</div>
                            </div>
                        </div>
                        <div v-if="current.citizen.phoneNo" class="sp-acts">
                            <a class="sp-round sp-round--call" :href="`tel:${current.citizen.phoneNo}`">
                                <span class="sp-round-btn"><q-icon name="bi-telephone-fill" size="19px" /></span>Call
                            </a>
                            <button type="button" class="sp-round" aria-label="Copy the number" @click="copy(current.citizen.phoneNo, 'Number copied')">
                                <span class="sp-round-btn"><q-icon name="bi-copy" size="17px" /></span>Copy
                            </button>
                        </div>
                    </div>
                </div>

                <div class="rc-block">
                    <div class="rc-block-title">where they are</div>
                    <div v-if="current.latitude !== null" class="sp-loc">
                        <div class="sp-minimap">
                            <SosMap :alerts="currentOnly" :selected="current" :trail="dialogTrail" />
                        </div>
                        <div class="sp-loc-foot">
                            <div class="col" style="min-width: 0;">
                                <div class="sp-where">{{ current.latitude.toFixed(6) }}, {{ current.longitude.toFixed(6) }}</div>
                                <div class="sp-chips">
                                    <span class="sp-chip" :class="{ 'sp-chip--ok': !current.closedAt && !isStale(current), 'sp-chip--bad': isStale(current) }">
                                        {{ current.closedAt ? 'last position' : isStale(current) ? 'phone stopped sending' : 'updated' }} {{ since(current.locatedAt) }}
                                    </span>
                                    <span v-if="current.accuracy" class="sp-chip">within {{ Math.round(current.accuracy) }} m</span>
                                </div>
                            </div>
                            <button type="button" class="sp-round" aria-label="Copy the position" @click="copy(`${current.latitude}, ${current.longitude}`, 'Position copied')">
                                <span class="sp-round-btn"><q-icon name="bi-copy" size="17px" /></span>Copy
                            </button>
                        </div>
                    </div>
                    <div v-else class="sp-note sp-note--bad">
                        <q-icon name="bi-geo-alt" size="22px" />
                        <div>No position received. Ask them where they are.</div>
                    </div>
                </div>

                <div v-if="current.status === 'cancelled' || current.closeNote" class="rc-block">
                    <div class="rc-block-title">how it ended</div>
                    <div v-if="current.status === 'cancelled'" class="sp-note">
                        <q-icon name="bi-telephone-outbound" size="22px" />
                        <div>The citizen cancelled it. Call to make sure they are safe.</div>
                    </div>
                    <div v-if="current.closeNote" class="sp-said">{{ current.closeNote }}</div>
                </div>
            </template>

            <template v-if="page === 'manage' && current">
                <div v-if="closing" class="sp-close">
                    <div class="sp-close-hero">
                        <span class="sp-close-ico"><q-icon name="bi-shield-check" size="30px" /></span>
                        <div class="sp-close-title">Close this SOS?</div>
                        <div class="sp-close-chips">
                            <span><q-icon name="bi-person" size="13px" />{{ current.citizen.name }}</span>
                            <span><q-icon :name="sosKind(current.kind).icon" size="13px" />{{ sosKind(current.kind).label }}</span>
                            <span><q-icon name="bi-clock" size="13px" />open for {{ elapsed(current.createdAt) }}</span>
                        </div>
                    </div>

                    <div class="sp-effects">
                        <div class="sp-effect">
                            <q-icon name="bi-bell" size="18px" />
                            <div>They are told the SOS was closed</div>
                        </div>
                        <div class="sp-effect">
                            <q-icon name="bi-geo-alt" size="18px" />
                            <div>Their phone stops sending its position</div>
                        </div>
                    </div>

                    <div class="sp-close-note">
                        <div class="rc-cap">what happened (optional)</div>
                        <div class="sp-quick">
                            <button
                                v-for="words in QUICK_NOTES" :key="words" type="button" class="sp-quick-btn"
                                :class="{ 'is-on': note === words }" :aria-pressed="note === words" @click="note = note === words ? '' : words"
                            >{{ words }}</button>
                        </div>
                        <q-input v-model="note" outlined type="textarea" rows="3" maxlength="500" counter autofocus placeholder="Or write it in your own words" />
                    </div>
                </div>
                <ManageActions v-else title="What would you like to do with this SOS?" sub="Answering happens at once. Closing asks first." :actions="actions" @pick="pickAction" />
            </template>
        </PreferenceDialog>
    </div>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useQuasar } from 'quasar';
import { api } from 'src/boot/axios';
import { useSosStore } from 'src/stores/sos-store';
import { sosKind } from 'src/utils/sosKinds';
import SosMap from 'src/components/SosMap.vue';
import SosAnalytics from 'src/components/SosAnalytics.vue';
import PreferenceRail from 'src/components/PreferenceRail.vue';
import PreferenceDialog from 'src/components/PreferenceDialog.vue';
import ManageActions from 'src/components/ManageActions.vue';
import RecordTrail from 'src/components/RecordTrail.vue';
import EmptyState from 'src/components/EmptyState.vue';
import { followSharedPeriod } from 'src/utils/sharedPeriod';

const sos = useSosStore();
const $q = useQuasar();

const PILLS = { open: 'rc-pill--bad', acknowledged: 'rc-pill--warn', resolved: 'rc-pill--ok', cancelled: 'rc-pill--off' };
const TONES = { open: 'bad', acknowledged: 'warn', resolved: 'ok', cancelled: 'off' };
const WORDS = { open: 'waiting', acknowledged: 'responding', resolved: 'closed', cancelled: 'cancelled' };
const EDGES = { open: '#C10015', acknowledged: '#E08600', resolved: 'var(--q-positive)', cancelled: '#C6C9CF' };
// one press fills the closing note; it can still be changed
const QUICK_NOTES = ['Help reached them', 'They are safe', 'False alarm', 'Could not reach them'];
const STATUS_FILTERS = [
    { value: 'all', label: 'All' }, { value: 'open', label: 'Waiting' }, { value: 'acknowledged', label: 'Responding' },
    { value: 'resolved', label: 'Closed' }, { value: 'cancelled', label: 'Cancelled' },
];
const PAGE_INFO = {
    overview: { icon: 'bi-grid', bg: '#E5EEFC', fg: '#204888', title: 'The alert', hint: 'Who it is and where they are.' },
    manage: { icon: 'bi-toggles', bg: '#FCE8E6', fg: '#A52E22', title: 'Manage it', hint: 'Answer it or close it.' },
};
// an open SOS whose phone has said nothing for this long is flagged
const STALE_MS = 60 * 1000;

const PERIODS = [{ value: 'week', label: 'Week' }, { value: 'month', label: 'Month' }, { value: 'year', label: 'Year' }];
const currentYear = new Date().getFullYear();

const history = ref([]); // the ended ones of the chosen period
const period = ref('year');
const year = ref(currentYear);
followSharedPeriod(period, year); // what is picked here is kept for the other pages
const rangeLabel = ref('');
const rangeSince = ref(null); // the first day of the chosen period
const refreshing = ref(false);
const analytics = ref(null);
const search = ref('');
const filter = ref('all');
const dialog = ref(false);
const page = ref('overview');
const selectedId = ref(null); // the last one opened or pointed at
const detail = ref(null); // one alert with its trail
const closing = ref(false); // the Manage page is asking what happened
const note = ref('');
const busyId = ref(null);

const now = ref(Date.now());
let ticker = null;

// the open ones (the unanswered first), then the ones that have ended, newest first
const all = computed(() => [...sos.alerts, ...history.value.filter(h => !sos.alerts.some(a => a.id === h.id))]);
const filtered = computed(() => {
    const term = search.value.trim().toLowerCase().replace(/^#/, '');
    return all.value.filter(a => (filter.value === 'all' || a.status === filter.value)
        && (!term || [a.citizen.name, a.citizen.phoneNo, String(a.id)].some(v => String(v || '').toLowerCase().includes(term))));
});
const byId = (id) => all.value.find(a => a.id === id) || (detail.value?.id === id ? detail.value : null);

const current = computed(() => byId(selectedId.value));
const currentOnly = computed(() => (current.value ? [current.value] : []));
const initials = computed(() => String(current.value?.citizen.name || '').split(/\s+/).filter(Boolean).slice(0, 2).map(w => w[0]).join('').toUpperCase());
// the main map follows the one that was opened while it is still open, and otherwise the first that waits
const focused = computed(() => sos.alerts.find(a => a.id === selectedId.value) || sos.alerts[0] || null);
const trailOf = (alert) => (alert && detail.value?.id === alert.id ? detail.value.trail || [] : []);
const mapTrail = computed(() => trailOf(focused.value));
const dialogTrail = computed(() => trailOf(current.value));

const respondingCount = computed(() => sos.alerts.filter(a => a.status === 'acknowledged').length);
// raised in the chosen period: the ended ones the server picked, and any still open from the same days
const inPeriod = computed(() => {
    const open = sos.alerts.filter(a => {
        if (!rangeSince.value) return false;
        const at = new Date(a.createdAt);
        return at >= rangeSince.value && at.getFullYear() <= year.value;
    });
    return [...open, ...history.value.filter(h => !sos.alerts.some(a => a.id === h.id))];
});
const countOf = (status) => inPeriod.value.filter(a => a.status === status).length;
const isStale = (a) => !a.closedAt && !!a.locatedAt && now.value - new Date(a.locatedAt).getTime() > STALE_MS;

const since = (at) => {
    const seconds = Math.max(0, Math.round((now.value - new Date(at).getTime()) / 1000));
    if (seconds < 60) return `${seconds}s ago`;
    if (seconds < 3600) return `${Math.floor(seconds / 60)}m ago`;
    if (seconds < 86400) return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}m ago`;
    return `${Math.floor(seconds / 86400)}d ago`;
};
// a running count since a moment: 0:42, 12:05, 1:03:20
const elapsed = (at) => {
    const seconds = Math.max(0, Math.floor((now.value - new Date(at).getTime()) / 1000));
    if (seconds >= 86400) return `${Math.floor(seconds / 86400)}d ${Math.floor((seconds % 86400) / 3600)}h`;
    const two = (n) => String(n).padStart(2, '0');
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    return hours ? `${hours}:${two(minutes)}:${two(seconds % 60)}` : `${minutes}:${two(seconds % 60)}`;
};
const positionWords = (a) => {
    if (a.latitude === null) return 'none received';
    if (isStale(a)) return `stopped ${since(a.locatedAt)}`;
    return `${since(a.locatedAt)}${a.accuracy ? ` · within ${Math.round(a.accuracy)} m` : ''}`;
};
const clock = (at) => (at ? new Date(at).toLocaleString('en-PH', { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '');

// ---- the window: the standard one, looking only, with the things to do on its Manage page
const canAct = computed(() => sos.alarmOn && !!current.value && !current.value.closedAt);
const pages = computed(() => [
    { key: 'overview', open: true, icon: 'bi-grid', label: 'overview', state: '' },
    ...(canAct.value ? [{ key: 'manage', open: true, icon: 'bi-toggles', label: 'manage', state: '' }] : []),
]);
const step = (by) => {
    const keys = pages.value.map(p => p.key);
    page.value = keys[Math.min(keys.length - 1, Math.max(0, keys.indexOf(page.value) + by))];
};
// an SOS that ends while its Manage page is open has nothing left to manage
watch(canAct, (can) => { if (!can) page.value = 'overview'; });

const trailFacts = computed(() => {
    const a = current.value;
    return [
        { label: 'Needs', value: sosKind(a.kind).label, icon: sosKind(a.kind).icon },
        { label: 'Raised', value: clock(a.createdAt), icon: 'bi-clock' },
        { label: 'Answered', value: a.acknowledgedAt ? clock(a.acknowledgedAt) : 'not yet', icon: 'bi-headset', dim: !a.acknowledgedAt },
        ...(a.closedAt ? [{ label: a.status === 'cancelled' ? 'Cancelled' : 'Closed', value: clock(a.closedAt), icon: 'bi-flag' }] : []),
    ];
});
const trailItems = computed(() => {
    const a = current.value;
    const items = [];
    if (a.closedAt) {
        items.push(a.status === 'cancelled'
            ? { id: 'ended', action: 'cancelled', actorLabel: a.citizen.name, description: 'Cancelled by the citizen', createdAt: a.closedAt }
            : { id: 'ended', action: 'completed', actorLabel: a.closedBy, description: 'SOS closed', createdAt: a.closedAt });
    }
    if (a.acknowledgedAt) items.push({ id: 'answered', action: 'responded', actorLabel: a.acknowledgedBy, description: 'A dispatcher is responding', createdAt: a.acknowledgedAt });
    items.push({ id: 'raised', action: 'created', actorLabel: a.citizen.name, description: 'SOS raised', createdAt: a.createdAt });
    return items;
});

const actions = computed(() => (current.value ? [
    ...(current.value.status === 'open' ? [{ key: 'respond', label: 'I am responding', hint: 'Stops the alarm and tells them a dispatcher has seen it.', icon: 'bi-headset', bg: '#FCE8E6', color: '#C10015' }] : []),
    { key: 'close', label: 'Close this SOS', hint: 'When they are safe or help has reached them.', icon: 'bi-flag', bg: '#E5EEFC', color: '#204888' },
] : []));
const pickAction = (key) => (key === 'respond' ? acknowledge(current.value.id) : askClose(current.value.id));

// ---- loading
const loadDetail = async (id) => {
    if (!id) return;
    try {
        const { data } = await api.get(`/sos/${id}`);
        detail.value = data.data;
    } catch (error) {
        console.error('Could not load the SOS:', error);
    }
};
// the same windows as the other pages: the week (from Monday), month or year up to today, or up to Dec 31 of a past year
const startOfPeriod = () => {
    const end = year.value === currentYear ? new Date() : new Date(year.value, 11, 31);
    const start = new Date(end.getFullYear(), end.getMonth(), end.getDate());
    if (period.value === 'week') start.setDate(start.getDate() - ((start.getDay() + 6) % 7));
    else if (period.value === 'month') start.setDate(1);
    else start.setMonth(0, 1);
    return start;
};
let asked = 0;
const loadHistory = async () => {
    const turn = ++asked;
    try {
        const { data } = await api.get('/sos', { params: { view: 'history', period: period.value, year: year.value } });
        if (turn !== asked) return; // another period was chosen meanwhile
        history.value = data.data || [];
        rangeSince.value = startOfPeriod();
        rangeLabel.value = data.range?.label || '';
    } catch (error) {
        console.error('Could not load the SOS history:', error);
    }
};
const setPeriod = (value) => {
    if (period.value === value) return;
    period.value = value;
    loadHistory();
};
const stepYear = (by) => {
    if (year.value + by > currentYear) return;
    year.value += by;
    loadHistory();
};
const refresh = async () => {
    refreshing.value = true;
    await Promise.all([sos.load(), loadHistory(), analytics.value?.load()]);
    refreshing.value = false;
};
// the trail wanted: of the open window, else of the one the main map follows
const wantedDetail = () => (dialog.value ? selectedId.value : focused.value?.id);

const open = (id) => {
    selectedId.value = id;
    page.value = 'overview';
    dialog.value = true;
    loadDetail(id);
};

watch(() => sos.alerts, (next, before) => {
    loadDetail(wantedDetail());
    // one that left the list has ended: the list on the right gets it from the history
    if (before?.some(a => !next.some(n => n.id === a.id))) loadHistory();
});
watch(() => sos.changes, loadHistory);
watch(() => focused.value?.id, () => loadDetail(wantedDetail()));
// the alarm banner stays off this page, except for someone else who waits while a window covers it
watch([dialog, selectedId], () => { sos.viewing = dialog.value ? selectedId.value : null; });
watch(() => sos.wanted, (id) => {
    if (!id) return;
    sos.wanted = null;
    open(id);
});

const fail = (error) => $q.notify({ type: 'negative', message: error.response?.data?.message || 'That did not reach the server. Try again.' });

const acknowledge = async (id) => {
    busyId.value = id;
    try {
        await sos.acknowledge(id);
        selectedId.value = id;
        page.value = 'overview';
        loadDetail(id);
    } catch (error) {
        fail(error);
        sos.load();
    } finally {
        busyId.value = null;
    }
};

// closing is asked about in the same window, on its Manage page
const askClose = (id) => {
    if (!dialog.value || selectedId.value !== id) open(id);
    page.value = 'manage';
    note.value = '';
    closing.value = true;
};
watch(page, (value) => { if (value !== 'manage') closing.value = false; });
watch(dialog, (on) => { if (!on) closing.value = false; });
const resolve = async () => {
    const id = current.value.id;
    const trail = trailOf(current.value);
    busyId.value = id;
    try {
        detail.value = { ...(await sos.resolve(id, note.value.trim())), trail };
        closing.value = false;
        note.value = '';
        loadHistory();
    } catch (error) {
        closing.value = false;
        fail(error);
        sos.load();
    } finally {
        busyId.value = null;
    }
};

const copy = async (text, message) => {
    try {
        await navigator.clipboard.writeText(text);
        $q.notify({ message });
    } catch {
        // the clipboard is closed to a page that is not on https or localhost
        $q.notify({ message: text, timeout: 8000 });
    }
};

onMounted(() => {
    ticker = setInterval(() => { now.value = Date.now(); }, 1000); // the waiting time counts up
    sos.load();
    loadHistory();
    loadDetail(focused.value?.id);
});
onBeforeUnmount(() => {
    clearInterval(ticker);
    sos.viewing = null;
});
</script>

<style scoped>
@media (min-width: 1201px) { .pref-header { padding-right: 396px; } }
.sp-btn { border-radius: 10px; font-weight: 700; }

/* the header controls: the same look and size as the period filter on the other pages */
.sp-controls { justify-content: flex-end; }
.sp-year-group { display: inline-flex; align-items: center; background: #F6F9FC; border: 1px solid #DCE4F0; border-radius: 8px; padding: 2px 4px; gap: 2px; }
.sp-year-value { min-width: 44px; text-align: center; font-size: 13px; font-weight: 600; font-variant-numeric: tabular-nums; color: #16233A; }
.sp-period-group { display: inline-flex; background: #F6F9FC; border: 1px solid #DCE4F0; border-radius: 8px; padding: 2px; gap: 2px; }
.sp-period-btn { background: transparent; color: #4C5C79; min-height: 26px; padding: 0 12px; border-radius: 4px; }
.sp-period-btn--active { background: var(--q-primary); color: #FFFFFF; }
/* the alarm switch: its own look (it is not a Week / Month / Year choice), as tall as the year stepper and the period switch beside it */
.sp-alarm-group { display: inline-flex; align-items: center; height: 44px; box-sizing: border-box; padding: 3px; gap: 2px; background: #EEF3FB; border-radius: 100px; }
.sp-alarm-btn { height: 38px; min-height: 38px; padding: 0 16px; border-radius: 100px !important; font-weight: 600; background: transparent; color: #4C5C79; }
.sp-alarm-btn--sound { background: #FFFFFF !important; color: var(--q-primary); box-shadow: 0 2px 6px rgba(32, 72, 136, .16); }
.sp-alarm-btn--muted { background: #FCE8E6 !important; color: #A52E22; }

.sp-cards { display: flex; flex-direction: column; gap: 12px; }
.sp-card { overflow: hidden; background: #fff; border: 1px solid #F3DDA8; border-radius: 14px; cursor: pointer; }
.sp-card--open { border-color: #EFB4BB; box-shadow: 0 8px 22px rgba(193, 0, 21, .12); }
.sp-card-top { display: flex; align-items: center; gap: 14px; padding: 14px 18px; background: #FFF4DB; color: #6B4600; }
.sp-card--open .sp-card-top { background: linear-gradient(135deg, #D7263D, #9C0B22); color: #fff; }
.sp-beacon { flex: none; display: flex; align-items: center; justify-content: center; width: 44px; height: 44px; border-radius: 50%; background: #fff; color: #9A6B00; }
.sp-card--open .sp-beacon { color: #C10015; animation: sp-ring 1.4s ease-out infinite; }
@keyframes sp-ring {
    0% { box-shadow: 0 0 0 0 rgba(255, 255, 255, .55); }
    100% { box-shadow: 0 0 0 12px rgba(255, 255, 255, 0); }
}
@media (prefers-reduced-motion: reduce) { .sp-card--open .sp-beacon { animation: none; } }
.sp-card-name { font-size: 17px; font-weight: 800; line-height: 1.25; }
.sp-card-id { font-size: 12px; opacity: .85; }
.sp-timer { flex: none; text-align: right; }
.sp-timer-value { font-size: 26px; font-weight: 800; line-height: 1.1; font-variant-numeric: tabular-nums; }
.sp-timer-label { font-size: 10.5px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; opacity: .85; }
.sp-facts { display: grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap: 10px; padding: 14px 18px; }
.sp-fact { display: flex; align-items: center; gap: 10px; padding: 10px 12px; background: #F6F9FC; border-radius: 10px; color: #204888; min-width: 0; }
.sp-fact span { display: block; font-size: 10.5px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; color: #8493AC; }
.sp-fact b { display: block; font-size: 13px; color: #16233A; overflow-wrap: anywhere; }
.sp-fact--bad { background: #FCE8E6; color: #A52E22; }
.sp-fact--bad b { color: #A52E22; }
.sp-card-actions { display: flex; flex-wrap: wrap; align-items: center; gap: 10px; padding: 12px 16px; border-top: 1px solid #EDF1F8; cursor: default; }
/* the card's buttons: the same height, each with its sign in a round badge */
.sp-act { display: inline-flex; align-items: center; justify-content: center; gap: 10px; height: 44px; padding: 0 20px 0 6px; border: 0; border-radius: 100px; font: inherit; font-size: 13.5px; font-weight: 700; white-space: nowrap; text-decoration: none; cursor: pointer; transition: transform .15s, box-shadow .15s, background .15s; }
.sp-act:hover { transform: translateY(-1px); }
.sp-act:focus-visible { outline: 2px solid var(--q-primary); outline-offset: 2px; }
.sp-act:disabled { opacity: .7; cursor: default; transform: none; }
.sp-act-ico { flex: none; display: flex; align-items: center; justify-content: center; width: 32px; height: 32px; border-radius: 50%; }
.sp-act--call { background: #E4F6EA; color: #156A31; }
.sp-act--call .sp-act-ico { background: #1C8A3B; color: #fff; }
.sp-act--respond { background: linear-gradient(135deg, #D7263D, #A50E27); color: #fff; box-shadow: 0 8px 18px rgba(193, 0, 21, .3); }
.sp-act--respond .sp-act-ico { background: #fff; color: #C10015; }
.sp-act--close { background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; box-shadow: 0 8px 18px rgba(32, 72, 136, .28); }
.sp-act--close .sp-act-ico { background: #fff; color: #204888; }
.sp-act--more { gap: 8px; padding: 0 16px; background: transparent; color: var(--q-primary); }
.sp-act--more:hover { background: #F1F5FB; transform: none; }
/* the window's one action: end the alert. Drawn like the card's "Close this SOS" (.sp-act--close) */
.sp-shut.q-btn { min-height: 44px; padding: 0 6px; border-radius: 100px; background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; font-weight: 700; box-shadow: 0 8px 18px rgba(32, 72, 136, .28); transition: transform .15s; }
.sp-shut.q-btn:hover { transform: translateY(-1px); }
.sp-shut-ico { flex: none; display: flex; align-items: center; justify-content: center; width: 32px; height: 32px; border-radius: 50%; background: #fff; color: #204888; }
.sp-shut-word { flex: 1; padding-right: 6px; font-size: 13.5px; }
/* what kind of help is asked for */
.sp-kind { flex: none; display: inline-flex; align-items: center; gap: 6px; padding: 3px 12px; border-radius: 100px; font-size: 12px; font-weight: 800; white-space: nowrap; }

.sp-mapbox { height: 420px; }
.sp-minimap { height: 260px; }
.sp-minimap :deep(.sm-map) { min-height: 0; border-radius: 0; }

/* in the window: who to call, and where they are */
.sp-contact { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px; padding: 14px 16px; border: 1px solid #E6ECF5; border-radius: 14px; }
.sp-who { display: flex; align-items: center; gap: 14px; }
.sp-acts { display: flex; gap: 12px; margin-left: auto; }
.sp-avatar { flex: none; display: flex; align-items: center; justify-content: center; width: 48px; height: 48px; border-radius: 50%; background: #E5EEFC; color: #204888; font-size: 16px; font-weight: 800; }
.sp-cap { font-size: 10.5px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; color: #8493AC; }
.sp-phone { font-size: 22px; font-weight: 800; color: #16233A; line-height: 1.3; font-variant-numeric: tabular-nums; white-space: nowrap; }
.sp-round { flex: none; display: flex; flex-direction: column; align-items: center; gap: 4px; min-width: 46px; padding: 0; border: 0; background: transparent; font: inherit; font-size: 11.5px; font-weight: 600; color: #4C5C79; text-decoration: none; cursor: pointer; }
.sp-round-btn { display: flex; align-items: center; justify-content: center; width: 44px; height: 44px; border-radius: 50%; background: #F1F5FB; color: #204888; transition: transform .15s; }
.sp-round:hover .sp-round-btn { transform: translateY(-1px); }
.sp-round--call .sp-round-btn { background: #1C8A3B; color: #fff; box-shadow: 0 6px 14px rgba(28, 138, 59, .3); }
/* the window's middle column gets very narrow on a small screen: the number matters more than the initials */
.sp-contact { container-type: inline-size; }
@container (max-width: 230px) {
    .sp-avatar { display: none; }
    .sp-phone { font-size: 19px; }
}
.sp-loc { overflow: hidden; border: 1px solid #E6ECF5; border-radius: 14px; }
.sp-loc-foot { display: flex; align-items: center; gap: 12px; padding: 12px 16px; border-top: 1px solid #E6ECF5; }
.sp-where { font-size: 15px; font-weight: 800; color: #16233A; font-variant-numeric: tabular-nums; }
.sp-chips { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 4px; }
.sp-chip { padding: 2px 10px; border-radius: 100px; background: #F1F5FB; color: #4C5C79; font-size: 11.5px; font-weight: 600; }
.sp-chip--ok { background: #E4F6EA; color: #1C6B35; }
.sp-chip--bad { background: #FCE8E6; color: #A52E22; }

/* closing, asked inside the window: the button is in the window's footer */
.sp-close { overflow: hidden; border: 1px solid #E6ECF5; border-radius: 16px; }
.sp-close-hero { display: flex; flex-direction: column; align-items: center; gap: 10px; padding: 24px 18px 20px; text-align: center; background: linear-gradient(180deg, #EAF1FF, #F8FAFF); }
.sp-close-ico { display: flex; align-items: center; justify-content: center; width: 64px; height: 64px; border-radius: 50%; background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; box-shadow: 0 0 0 8px rgba(47, 98, 181, .14); }
.sp-close-title { font-size: 20px; font-weight: 800; color: #16233A; line-height: 1.25; margin-top: 4px; }
.sp-close-chips { display: flex; flex-wrap: wrap; justify-content: center; gap: 6px; }
.sp-close-chips span { display: inline-flex; align-items: center; gap: 6px; padding: 4px 12px; border: 1px solid #DCE4F0; border-radius: 100px; background: #fff; font-size: 12px; font-weight: 600; color: #4C5C79; font-variant-numeric: tabular-nums; }
.sp-effects { display: grid; grid-template-columns: repeat(auto-fit, minmax(190px, 1fr)); gap: 10px; padding: 14px 16px; border-bottom: 1px solid #EDF1F8; }
.sp-effect { display: flex; align-items: center; gap: 10px; padding: 10px 12px; border-radius: 10px; background: #FFF6E0; color: #7A5200; font-size: 12.5px; font-weight: 600; line-height: 1.35; }
.sp-effect .q-icon { flex: none; }
.sp-close-note { padding: 14px 16px 6px; }
.sp-quick { display: flex; flex-wrap: wrap; gap: 8px; margin: 6px 0 12px; }
.sp-quick-btn { padding: 6px 14px; border: 1px solid #DCE4F0; border-radius: 100px; background: #fff; font: inherit; font-size: 12.5px; font-weight: 600; color: #4C5C79; cursor: pointer; transition: background .15s, color .15s; }
.sp-quick-btn:hover { background: #F1F5FB; }
.sp-quick-btn.is-on { background: var(--q-primary); border-color: var(--q-primary); color: #fff; }
.sp-said { margin-top: 10px; font-size: 13px; color: #16233A; white-space: pre-wrap; overflow-wrap: anywhere; }

.sp-note { display: flex; align-items: center; gap: 12px; padding: 14px 16px; border: 1px solid #F3DDA8; border-radius: 12px; background: #FFF6E0; color: #8A5B00; font-size: 13px; }
.sp-note--bad { border-color: #F3C4BF; background: #FCE8E6; color: #A52E22; }
</style>
