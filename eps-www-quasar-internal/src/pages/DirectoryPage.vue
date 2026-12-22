<template>
    <div>
        <div class="sticky-header q-pb-md">
            <div class="rc-header pref-header" style="margin-bottom: 0;">
                <div>
                    <div class="rc-eyebrow">emergency hotlines and offices</div>
                    <div class="text-h5 text-capitalize">directory</div>
                </div>
            </div>
        </div>

        <div class="rc-shell">
            <div class="rc-main">
                <div class="ov-title">who the citizens can call</div>
                <div class="ov-kpi-grid q-mb-lg">
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-telephone" size="16px" /> entries</div><div class="ov-kpi-value">{{ rows.length }}</div><div class="ov-kpi-sub">in all</div></div>
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-eye" size="16px" /> shown</div><div class="ov-kpi-value">{{ shownCount }}</div><div class="ov-kpi-sub">in the citizen app</div></div>
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-eye-slash" size="16px" /> hidden</div><div class="ov-kpi-value">{{ rows.length - shownCount }}</div><div class="ov-kpi-sub">not shown until checked</div></div>
                </div>

                <div v-if="rows.length - shownCount" class="dr-warn q-mb-lg">
                    <q-icon name="bi-telephone-outbound" size="22px" />
                    <div>Some numbers are hidden. Call each one to check that it works, then open it and choose <b>Show it to citizens</b>.</div>
                </div>

                <div v-if="groups.length" class="dr-grid">
                    <div v-for="g in groups" :key="g.value" class="ov-card">
                        <div class="ov-card-head"><div class="ov-card-title"><q-icon :name="g.icon" size="15px" class="q-mr-xs" />{{ g.label }}</div><div class="ov-card-note">{{ g.rows.length }}</div></div>
                        <div v-for="e in g.rows" :key="e.id" class="dr-row" :class="{ 'dr-row--off': !e.isActive }" @click="open(e)">
                            <div class="col" style="min-width: 0;">
                                <div class="dr-name">{{ e.name }}</div>
                                <div class="dr-numbers">{{ e.numbers }}</div>
                            </div>
                            <span v-if="!e.isActive" class="rc-pill rc-pill--off">hidden</span>
                        </div>
                    </div>
                </div>
                <EmptyState v-else-if="!loading" icon="bi-telephone" title="Nothing in the directory" hint="Press Add to put in the first number." />
            </div>

            <PreferenceRail
                title="directory" :shown="filtered.length" :total="rows.length"
                v-model:search="search" placeholder="Search name or number..."
                :filters="STATUS_FILTERS" v-model:filter="statusFilter"
                :filters2="KIND_FILTERS" v-model:filter2="kindFilter" filters2-label="kind"
                :loading="loading" icon="bi-telephone" @add="open(null)"
            >
                <div
                    v-for="e in filtered" :key="e.id" class="rc-item rc-item--click"
                    :style="{ borderLeftColor: e.isActive ? 'var(--q-positive)' : '#C6C9CF' }" @click="open(e)"
                >
                    <div class="row items-center justify-between no-wrap">
                        <div class="text-caption text-weight-bold text-uppercase ellipsis">{{ e.name }}</div>
                        <span class="rc-pill q-ml-xs" :class="e.isActive ? 'rc-pill--ok' : 'rc-pill--off'">{{ e.isActive ? 'shown' : 'hidden' }}</span>
                    </div>
                    <div class="text-caption text-grey q-mt-xs ellipsis">{{ kindOf(e.category).label }} &middot; {{ e.numbers }}</div>
                </div>
            </PreferenceRail>
        </div>

        <PreferenceDialog
            v-model="dialog" eyebrow="directory" :title="isEdit ? (editing ? 'modify entry' : 'directory entry') : 'new entry'"
            :pages="pages" :page="page" :info="PAGE_INFO[page]" :checks="checks" :problems="problems" :issues="saveIssues.issues.value"
            :is-edit="isEdit" :readonly="isEdit && !editing" :lock-hint="!isEdit && !stepDone(page) && page !== 'review'"
            submit-label="save" :submit-disabled="submitDisabled" submit-hint="Go through the steps first." :loading="saving"
            @go="wizard.go" @step="wizard.stepBy" @submit="save()"
        >
            <template #rail-foot>
                <button v-if="isEdit && editing" type="button" class="pd-cancel" @click="stopEditing">
                    <q-icon name="bi-x-circle" size="14px" />
                    <span>Leave without saving: <b>Cancel</b></span>
                    <q-icon name="bi-arrow-left-short" size="18px" />
                </button>
            </template>

            <template #readonly-rail>
                <RecordTrail
                    v-if="current" module="directory" :entity-id="current.id" :created-at="current.createdAt" icon="bi-telephone"
                    :headline="current.name" :subline="kindOf(current.category).label" :status="trailStatus"
                    link-text="Change or hide it in" @manage="wizard.go('manage')"
                />
            </template>

            <div v-if="isEdit && page === 'overview' && current" class="rc-block">
                <div class="rc-block-title">the entry</div>
                <div class="rc-facts">
                    <div v-for="row in factsOf(current)" :key="row.label" class="rc-fact" :class="{ 'rc-fact--top': row.wrap }">
                        <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                        <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value" :class="{ 'rc-fact-value--wrap': row.wrap }">{{ row.value || 'Not given' }}</span></span>
                    </div>
                </div>
            </div>

            <div v-if="isEdit && page === 'manage' && current">
                <ManageActions title="What would you like to do with this entry?" :actions="actions" @pick="pick" />
            </div>

            <div v-show="page === 'details'" class="rc-block">
                <div class="rc-block-title">who to call</div>
                <div class="rc-cap" :class="{ 'rc-cap--bad': tried && !nameOk }">{{ tried && !nameOk ? 'a name is required' : 'name' }}</div>
                <q-input v-model="form.name" dense outlined maxlength="120" hide-bottom-space />

                <div class="rc-cap q-mt-md">kind</div>
                <div class="dr-kinds" role="radiogroup" aria-label="Kind">
                    <button
                        v-for="k in KINDS" :key="k.value" type="button" role="radio" :aria-checked="form.category === k.value"
                        class="dr-kind" :class="{ 'dr-kind--on': form.category === k.value }" @click="form.category = k.value"
                    >
                        <span class="dr-kind-ic"><q-icon :name="k.icon" size="17px" /></span>
                        <span class="dr-kind-label">{{ k.label }}</span>
                        <span class="dr-kind-tick"><q-icon name="bi-check-lg" size="12px" /></span>
                    </button>
                </div>

                <div class="rc-cap q-mt-md" :class="{ 'rc-cap--bad': tried && !numbersOk }">{{ tried && !numbersOk ? 'give a number: digits, spaces, + - ( )' : 'numbers (one, or several separated by /)' }}</div>
                <q-input v-model="form.numbers" dense outlined maxlength="200" placeholder="(072) 000-0000 / 0900-000-0000" hide-bottom-space />

                <div class="rc-cap q-mt-md">what they help with (optional)</div>
                <q-input v-model="form.description" dense outlined maxlength="255" hide-bottom-space />

                <div class="pf-grid pf-grid--2 q-mt-md">
                    <div>
                        <div class="rc-cap">address (optional)</div>
                        <q-input v-model="form.address" dense outlined maxlength="200" hide-bottom-space />
                    </div>
                    <div>
                        <div class="rc-cap">order in the list (smaller is higher)</div>
                        <q-input v-model.number="form.sortOrder" type="number" min="0" max="999" dense outlined hide-bottom-space />
                    </div>
                </div>
            </div>

            <div v-if="page === 'review'" class="rc-block">
                <div class="rc-block-title">about to be added</div>
                <div class="rc-facts">
                    <div v-for="row in factsOf(form)" :key="row.label" class="rc-fact" :class="{ 'rc-fact--top': row.wrap }">
                        <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                        <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value" :class="{ 'rc-fact-value--wrap': row.wrap }">{{ row.value || 'Not given' }}</span></span>
                    </div>
                </div>
                <q-toggle v-model="form.publish" label="Show it to citizens now" class="q-mt-md" />
                <div class="cc-note"><q-icon name="bi-telephone-outbound" size="16px" /><span>Call the number before showing it: a wrong emergency number can cost a life.</span></div>
            </div>
        </PreferenceDialog>
    </div>
</template>

<script setup>
import { ref, reactive, computed, onMounted } from 'vue';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import { api } from 'src/boot/axios';
import { Toast } from 'src/boot/sweetalert';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { usePrefWizard } from 'src/composables/usePrefWizard';
import { useSaveIssues } from 'src/composables/useSaveIssues';
import PreferenceRail from 'src/components/PreferenceRail.vue';
import PreferenceDialog from 'src/components/PreferenceDialog.vue';
import ManageActions from 'src/components/ManageActions.vue';
import RecordTrail from 'src/components/RecordTrail.vue';
import EmptyState from 'src/components/EmptyState.vue';

// the same kinds the API accepts (models/directoryEntry.js)
const KINDS = [
    { value: 'emergency', label: 'Emergency', icon: 'bi-exclamation-octagon' },
    { value: 'disaster', label: 'Disaster', icon: 'bi-cloud-lightning-rain' },
    { value: 'police', label: 'Police', icon: 'bi-shield' },
    { value: 'fire', label: 'Fire', icon: 'bi-fire' },
    { value: 'medical', label: 'Medical', icon: 'bi-hospital' },
    { value: 'utilities', label: 'Utilities', icon: 'bi-lightning-charge' },
    { value: 'office', label: 'City offices', icon: 'bi-building' },
];
const kindOf = (value) => KINDS.find(k => k.value === value) || KINDS[0];
const STATUS_FILTERS = [{ value: 'all', label: 'All' }, { value: 'shown', label: 'Shown' }, { value: 'hidden', label: 'Hidden' }];
const KIND_FILTERS = [{ value: 'all', label: 'All' }, ...KINDS.map(k => ({ value: k.value, label: k.label }))];

const rows = ref([]);
const loading = ref(true);
const search = ref('');
const statusFilter = ref('all');
const kindFilter = ref('all');
const shownCount = computed(() => rows.value.filter(e => e.isActive).length);
const filtered = computed(() => {
    const term = search.value.trim().toLowerCase();
    return rows.value.filter(e => {
        if (statusFilter.value === 'shown' && !e.isActive) return false;
        if (statusFilter.value === 'hidden' && e.isActive) return false;
        if (kindFilter.value !== 'all' && e.category !== kindFilter.value) return false;
        return !term || [e.name, e.numbers, e.description].some(v => String(v || '').toLowerCase().includes(term));
    });
});
const groups = computed(() => KINDS
    .map(k => ({ ...k, rows: filtered.value.filter(e => e.category === k.value) }))
    .filter(g => g.rows.length));

const fetchData = async ({ quiet = false } = {}) => {
    if (!quiet) loading.value = true;
    try {
        const { data } = await api.get('/directory');
        rows.value = data.data;
    } catch (error) {
        Toast.fire({ icon: 'error', title: error.response?.data?.message || 'The directory could not be loaded.' });
    } finally {
        loading.value = false;
    }
};
useLiveRefresh(['directory'], () => fetchData({ quiet: true }));
onMounted(fetchData);

// ---- the dialog
const dialog = ref(false);
const saving = ref(false);
const editing = ref(false);
const id = ref(null);
const current = computed(() => rows.value.find(e => e.id === id.value) || null);
const isEdit = computed(() => id.value !== null);
const blank = () => ({ name: '', category: 'emergency', numbers: '', description: '', address: '', sortOrder: 0, publish: true });
const form = reactive(blank());
const tried = ref(false);

const nameOk = computed(() => !!form.name.trim());
const numbersOk = computed(() => {
    const list = form.numbers.split(/[/,;\n]+/).map(n => n.trim()).filter(Boolean);
    return list.length > 0 && list.every(n => /^[0-9+()\- ]{3,30}$/.test(n) && n.replace(/\D/g, '').length >= 3);
});
const stepDone = (key) => (key === 'details' ? nameOk.value && numbersOk.value : true);
const ORDER = () => (isEdit.value ? (editing.value ? ['details'] : ['overview', 'manage']) : ['details', 'review']);
const wizard = usePrefWizard({ order: () => ORDER(), stepDone, isEdit, onBlocked: () => { tried.value = true; } });
const page = wizard.page;
const saveIssues = useSaveIssues({ order: ORDER, goTo: key => wizard.go(key), pageOf: () => 'details', fallback: 'details', clearOn: () => form });

const PAGE_INFO = {
    overview: { icon: 'bi-grid', bg: '#E5EEFC', fg: '#204888', title: 'The entry', hint: 'Who it is and their numbers.' },
    manage: { icon: 'bi-toggles', bg: '#FCE8E6', fg: '#A52E22', title: 'Manage it', hint: 'Change it, show it or hide it.' },
    details: { icon: 'bi-telephone', bg: '#E5EEFC', fg: '#204888', title: 'Who to call', hint: 'The name and the numbers.' },
    review: { icon: 'bi-clipboard-check', bg: '#EDE7F6', fg: '#5E35B1', title: 'Review it', hint: 'Check the numbers, then add it.' },
};
const ICONS = { overview: 'bi-grid', manage: 'bi-toggles', details: 'bi-telephone', review: 'bi-clipboard-check' };
const pages = computed(() => ORDER().map(key => ({
    key, open: wizard.isOpen(key), icon: ICONS[key], label: key,
    state: key === 'details' ? (stepDone('details') ? 'ok' : (tried.value ? 'bad' : '')) : '',
})));
const checks = computed(() => [
    { key: 'name', page: 'details', required: true, ok: nameOk.value, title: 'The name', detail: nameOk.value ? form.name.trim() : 'Who answers.' },
    { key: 'numbers', page: 'details', required: true, ok: numbersOk.value, title: 'The number', detail: numbersOk.value ? form.numbers : 'At least one.' },
]);
const problems = computed(() => (tried.value && !stepDone('details') ? ['Give a name and a number.'] : []));
const submitDisabled = computed(() => (isEdit.value ? !editing.value : page.value !== 'review'));

const factsOf = (e) => [
    { label: 'Name', value: e.name, icon: 'bi-tag', tone: 'blue' },
    { label: 'Kind', value: kindOf(e.category).label, icon: kindOf(e.category).icon, tone: 'purple' },
    { label: 'Numbers', value: e.numbers, icon: 'bi-telephone', tone: 'teal', wrap: true },
    { label: 'Helps with', value: e.description, icon: 'bi-info-circle', tone: 'amber', wrap: true },
    { label: 'Address', value: e.address, icon: 'bi-geo-alt', tone: 'red', wrap: true },
];

const fill = (e) => {
    Object.assign(form, blank(), e ? { name: e.name, category: e.category, numbers: e.numbers, description: e.description || '', address: e.address || '', sortOrder: e.sortOrder || 0 } : {});
    tried.value = false;
    saveIssues.clear();
};
const open = (e) => {
    id.value = e ? e.id : null;
    editing.value = false;
    fill(e);
    wizard.reset();
    dialog.value = true;
};
const startEditing = () => { fill(current.value); editing.value = true; wizard.go('details'); };
const stopEditing = () => { editing.value = false; wizard.go('manage'); };

const actions = computed(() => (current.value ? [
    { key: 'modify', label: 'Modify the entry', hint: 'Change the name, numbers or details.', icon: 'bi-pencil-square', bg: '#E5EEFC', color: '#204888' },
    current.value.isActive
        ? { key: 'disable', label: 'Hide it from citizens', hint: 'It stays on file and can be shown again.', icon: 'bi-eye-slash', bg: '#FCE8E6', color: '#C0392B' }
        : { key: 'enable', label: 'Show it to citizens', hint: 'Only after you have called the number and it works.', icon: 'bi-eye', bg: '#E4F6EA', color: '#1C8A3B' },
] : []));

const pick = async (key) => {
    if (key === 'modify') return startEditing();
    const on = key === 'enable';
    const result = await Swal.fire({
        title: 'Confirm',
        html: on ? `Show <b>${current.value.numbers}</b> to citizens? Call it first if you have not.` : 'Hide this entry from citizens?',
        icon: on ? 'question' : 'warning', showCancelButton: true, confirmButtonText: 'confirm', cancelButtonText: 'cancel', reverseButtons: true,
    });
    if (!result.isConfirmed) return;
    saving.value = true;
    try {
        const { data } = await api.post(`/directory/${id.value}/${key}`);
        await fetchData({ quiet: true });
        Toast.fire({ icon: 'success', title: data.message });
    } catch (error) {
        Toast.fire({ icon: 'error', title: error.response?.data?.message || 'That did not work. Try again.' });
    } finally {
        saving.value = false;
    }
};

const save = async () => {
    if (!stepDone('details')) { tried.value = true; wizard.go('details'); return; }
    const { publish, ...fields } = form;
    saving.value = true;
    try {
        const { data } = await api.post(isEdit.value ? `/directory/${id.value}/update` : '/directory', isEdit.value ? fields : { ...fields, isActive: publish });
        dialog.value = false;
        await fetchData({ quiet: true });
        Toast.fire({ icon: 'success', title: data.message });
    } catch (error) {
        saveIssues.report(error, 'The entry could not be saved.');
    } finally {
        saving.value = false;
    }
};

const trailStatus = computed(() => (current.value?.isActive ? { label: 'shown', tone: 'ok' } : { label: 'hidden', tone: 'off' }));
</script>

<style scoped>
@media (min-width: 1201px) { .pref-header { padding-right: 396px; } }
.dr-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 16px; align-items: start; }
.dr-row { display: flex; align-items: center; gap: 10px; padding: 10px 0; border-top: 1px solid #EDF1F8; cursor: pointer; }
.dr-row:hover .dr-name { color: var(--q-primary); }
.dr-row--off { opacity: .6; }
.dr-name { font-size: 13px; font-weight: 700; color: #16233A; }
.dr-numbers { font-size: 13px; color: #4C5C79; overflow-wrap: anywhere; }
.dr-warn { display: flex; align-items: center; gap: 12px; padding: 14px 16px; border: 1px solid #F3DDA8; border-radius: 12px; background: #FFF6E0; color: #8A5B00; font-size: 13px; }
/* the kind of entry: a tile for each, the one picked has a blue frame, a filled symbol and a tick */
.dr-kinds { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 8px; }
.dr-kind { position: relative; display: flex; align-items: center; gap: 10px; padding: 7px 12px 7px 7px; border: 2px solid #E3EAF4; border-radius: 16px; background: #fff; color: #3B4A66; font: inherit; text-align: left; cursor: pointer; transition: border-color .15s, background .15s, box-shadow .15s, transform .15s; }
.dr-kind:hover { border-color: #C5D5F0; background: #FAFCFF; }
.dr-kind:focus-visible { outline: 0; box-shadow: 0 0 0 3px rgba(0, 78, 168, .35); }
.dr-kind:active { transform: scale(.98); }
.dr-kind-ic { flex: none; display: inline-flex; align-items: center; justify-content: center; width: 34px; height: 34px; border-radius: 50%; background: #EEF3FB; color: #4C6FA8; transition: background .15s, color .15s; }
.dr-kind-label { flex: 1 1 auto; min-width: 0; font-size: 13px; font-weight: 600; line-height: 1.2; }
.dr-kind-tick { flex: none; display: inline-flex; align-items: center; justify-content: center; width: 18px; height: 18px; border-radius: 50%; background: var(--q-primary); color: #fff; opacity: 0; transform: scale(.5); transition: opacity .15s, transform .2s cubic-bezier(.34, 1.56, .64, 1); }
.dr-kind--on { border-color: var(--q-primary); background: #EEF3FB; box-shadow: 0 8px 20px -14px rgba(0, 78, 168, .6); color: #16233A; }
.dr-kind--on .dr-kind-ic { background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; }
.dr-kind--on .dr-kind-tick { opacity: 1; transform: scale(1); }
</style>
