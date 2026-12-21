<template>
    <div class="rc-shell">
        <div class="rc-main">
            <div class="ov-title">the SOS categories</div>
            <div class="ov-kpi-grid q-mb-lg">
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-tags" size="16px" /> categories</div><div class="ov-kpi-value">{{ rows.length }}</div><div class="ov-kpi-sub">kinds of help</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-check-circle" size="16px" /> active</div><div class="ov-kpi-value">{{ active.length }}</div><div class="ov-kpi-sub">citizens can pick them</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-slash-circle" size="16px" /> inactive</div><div class="ov-kpi-value">{{ rows.length - active.length }}</div><div class="ov-kpi-sub">switched off</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-exclamation-octagon" size="16px" /> SOS with a kind</div><div class="ov-kpi-value">{{ used }}</div><div class="ov-kpi-sub">all time</div></div>
            </div>

            <div class="ov-duo q-mb-lg">
                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">what the phone shows</div><div class="ov-card-note">in this order</div></div>
                    <div class="sc-pills">
                        <button v-for="k in active" :key="k.id" type="button" class="sc-pill" :style="pillStyle(k)" @click="openEdit(k)">
                            <q-icon :name="sosKind(k).icon" size="14px" />{{ k.label }}
                        </button>
                    </div>
                    <div v-if="!active.length" class="ov-empty">none: an SOS is sent without asking what kind</div>
                    <div class="ov-card-foot">A citizen may pick one before or after sending an SOS. It is never required, so an SOS is not held up by it.</div>
                </div>

                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">most asked for</div><div class="ov-card-note">all time</div></div>
                    <div v-for="k in mostUsed" :key="k.id" class="ov-step">
                        <div class="ov-step-top">
                            <q-icon :name="sosKind(k).icon" size="14px" :style="{ color: k.color }" />
                            <span class="ov-step-label">{{ k.label }}</span>
                            <span class="ov-step-count">{{ k.used }}</span>
                            <span class="ov-step-pct">{{ share(k.used) }}%</span>
                        </div>
                        <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: share(k.used) + '%', background: k.color }"></div></div>
                    </div>
                    <div v-if="!mostUsed.length" class="ov-empty">no SOS has named a kind yet</div>
                </div>
            </div>
        </div>

        <PreferenceRail
            title="categories" :shown="filteredRows.length" :total="rows.length"
            v-model:search="search" placeholder="Search name..."
            :filters="STATUS_FILTERS" v-model:filter="statusFilter"
            :loading="PreferenceStore.isLoadingTable" icon="bi-tags" @add="openCreate"
        >
            <div
                v-for="k in filteredRows" :key="k.id"
                class="rc-item rc-item--click" :style="{ borderLeftColor: k.isActive ? k.color : '#C6C9CF' }"
                @click="openEdit(k)"
            >
                <div class="row items-center justify-between no-wrap">
                    <div class="row items-center no-wrap q-gutter-x-sm ellipsis">
                        <q-icon :name="sosKind(k).icon" size="14px" :style="{ color: k.color }" />
                        <div class="text-caption text-weight-bold text-uppercase ellipsis">{{ k.label }}</div>
                    </div>
                    <span class="rc-pill" :class="k.isActive ? 'rc-pill--ok' : 'rc-pill--off'">{{ k.isActive ? 'active' : 'inactive' }}</span>
                </div>
                <div class="text-caption text-grey q-mt-xs">Order {{ k.sortOrder }} &middot; {{ k.used }} SOS</div>
            </div>
        </PreferenceRail>

        <PreferenceDialog
            v-model="PreferenceStore.dialog" eyebrow="SOS category preference" :title="isEdit ? 'modify category' : 'new category'"
            :pages="pages" :page="page" :info="PAGE_INFO[page]" :checks="checks" :problems="problems" :issues="saveIssues.issues.value"
            :is-edit="isEdit" :readonly="isEdit && !editing" :lock-hint="!isEdit && !stepDone(page) && page !== 'review'"
            submit-label="submit" :submit-disabled="submitDisabled" :submit-hint="submitHint"
            :loading="PreferenceStore.isLoading"
            @before-show="saveIssues.clear(); openDialog()" @go="wizard.go" @step="wizard.stepBy" @submit="save()"
        >
            <template #rail-foot>
                <button v-if="isEdit && editing" type="button" class="pd-cancel" @click="stopEditing">
                    <q-icon name="bi-x-circle" size="14px" />
                    <span>Leave without saving: <b>Cancel</b></span>
                    <q-icon name="bi-arrow-left-short" size="18px" />
                    <q-tooltip>Go back to the category without saving</q-tooltip>
                </button>
            </template>

            <template #readonly-rail>
                <RecordTrail v-if="current" module="soscategory" :entity-id="current.id" :created-at="current.createdAt" :icon="sosKind(current).icon" :headline="current.label" subline="A kind of help an SOS can ask for" :status="trailStatus" :facts="trailFacts" @manage="wizard.go('manage')" />
            </template>

            <!-- ======================= OVERVIEW ======================= -->
            <div v-if="isEdit && page === 'overview' && current">
                <div class="rc-block">
                    <div class="rc-block-title">as it is shown</div>
                    <span class="sc-pill sc-pill--big" :style="pillStyle(current)"><q-icon :name="sosKind(current).icon" size="18px" />{{ current.label }}</span>
                </div>
                <div class="rc-block">
                    <div class="rc-block-title">about it</div>
                    <div class="rc-facts">
                        <div v-for="row in trailFacts" :key="row.label" class="rc-fact">
                            <span class="rc-ico rc-ico--blue"><q-icon :name="row.icon" size="16px" /></span>
                            <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value">{{ row.value }}</span></span>
                        </div>
                    </div>
                </div>
            </div>

            <!-- ======================= MANAGE ======================= -->
            <div v-if="isEdit && page === 'manage' && current">
                <ManagePanel
                    what="category" :is-active="current.isActive"
                    modify-text="Change its name, sign, colour and order. The Details page opens once you press Modify."
                    @modify="startEditing" @disable="setActive(current, false)" @enable="setActive(current, true)"
                />
            </div>

            <div v-show="page === 'details'">
                <div v-if="isEdit && current && !current.isActive" class="rc-empty">
                    <q-icon name="bi-slash-circle" size="36px" />
                    <div class="rc-empty-t">This category is switched off</div>
                    <div class="rc-empty-d">Enable it from the Manage page to change it again.</div>
                </div>
                <template v-else>
                    <div class="rc-block">
                        <div class="rc-block-title">name and order</div>
                        <div class="rc-cap" :class="{ 'rc-cap--bad': errors.label }">{{ errors.label || 'name' }}</div>
                        <q-input dense v-model="form.label" outlined :error="!!errors.label" no-error-icon hide-bottom-space maxlength="30" />
                        <div class="rc-field-foot"><span>One or two words: it has to fit on a small button.</span><span>{{ form.label.trim().length }} / 30</span></div>
                        <div class="rc-cap q-mt-md">order in the list</div>
                        <q-input dense v-model.number="form.sortOrder" type="number" min="0" max="999" outlined hide-bottom-space />
                        <div class="rc-field-foot"><span>The smaller number comes first.</span></div>
                    </div>

                    <div class="rc-block">
                        <div class="rc-block-title">sign and colour</div>
                        <div class="rc-cap">sign</div>
                        <div class="sc-choices">
                            <button
                                v-for="(icon, key) in SOS_ICONS" :key="key" type="button" class="sc-icon" :class="{ 'is-on': form.icon === key }"
                                :aria-pressed="form.icon === key" :aria-label="key" @click="form.icon = key"
                            ><q-icon :name="icon" size="18px" /></button>
                        </div>
                        <div class="rc-cap q-mt-md">colour</div>
                        <div class="sc-choices">
                            <button
                                v-for="color in SOS_COLORS" :key="color" type="button" class="sc-swatch" :class="{ 'is-on': form.color === color }"
                                :style="{ background: color }" :aria-pressed="form.color === color" :aria-label="color" @click="form.color = color"
                            ><q-icon v-if="form.color === color" name="bi-check-lg" size="16px" /></button>
                        </div>
                        <div class="rc-cap q-mt-md">preview</div>
                        <span class="sc-pill sc-pill--big" :style="pillStyle(form)"><q-icon :name="sosKind(preview).icon" size="18px" />{{ preview.label }}</span>
                    </div>
                </template>
            </div>

            <div v-if="page === 'review'" class="rc-block">
                <div class="rc-block-title">about to be created</div>
                <span class="sc-pill sc-pill--big q-mb-md" :style="pillStyle(form)"><q-icon :name="sosKind(preview).icon" size="18px" />{{ preview.label }}</span>
                <div class="rc-facts">
                    <div class="rc-fact">
                        <span class="rc-ico rc-ico--amber"><q-icon name="bi-tag" size="16px" /></span>
                        <span class="rc-fact-text"><span class="rc-fact-label">Name</span><span class="rc-fact-value">{{ form.label || 'Not given' }}</span></span>
                        <q-space />
                        <q-btn flat no-caps size="sm" color="primary" label="Change" @click="wizard.go('details')" />
                    </div>
                    <div class="rc-fact">
                        <span class="rc-ico rc-ico--blue"><q-icon name="bi-sort-numeric-down" size="16px" /></span>
                        <span class="rc-fact-text"><span class="rc-fact-label">Order</span><span class="rc-fact-value">{{ form.sortOrder }}</span></span>
                    </div>
                </div>
            </div>
        </PreferenceDialog>
    </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref, watch } from 'vue';
import moment from 'moment';
import { api } from 'src/boot/axios';
import { Toast } from 'src/boot/sweetalert';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { usePrefWizard } from 'src/composables/usePrefWizard';
import { useSaveIssues } from 'src/composables/useSaveIssues';
import { usePreferenceStore } from 'src/stores/preference-store';
import { SOS_COLORS, SOS_ICONS, sosKind } from 'src/utils/sosKinds';
import ManagePanel from 'src/components/ManagePanel.vue';
import RecordTrail from 'src/components/RecordTrail.vue';
import PreferenceDialog from './PreferenceDialog.vue';
import PreferenceRail from './PreferenceRail.vue';

const PreferenceStore = usePreferenceStore();
// the store is remembered across a reload; a window left open then would come back before the list is there
PreferenceStore.dialog = false;
PreferenceStore.isEdit = false;

const rows = ref([]);
const search = ref('');
const statusFilter = ref('all');
const STATUS_FILTERS = [{ value: 'all', label: 'All' }, { value: 'active', label: 'Active' }, { value: 'inactive', label: 'Inactive' }];
const filteredRows = computed(() => {
    const term = search.value.trim().toLowerCase();
    return rows.value.filter((k) => {
        if (statusFilter.value === 'active' && !k.isActive) return false;
        if (statusFilter.value === 'inactive' && k.isActive) return false;
        return !term || k.label.toLowerCase().includes(term);
    });
});
const active = computed(() => rows.value.filter((k) => k.isActive));
const used = computed(() => rows.value.reduce((sum, k) => sum + k.used, 0));
const share = (count) => (used.value ? Math.round((count / used.value) * 100) : 0);
const mostUsed = computed(() => rows.value.filter((k) => k.used).sort((a, b) => b.used - a.used).slice(0, 5));
const pillStyle = (k) => {
    const look = sosKind(k);
    return { background: look.bg, color: look.ink };
};

// ---- the dialog
const id = ref(null);
const current = computed(() => rows.value.find((k) => k.id === id.value) || null);
const form = reactive({ label: '', icon: 'shield', color: SOS_COLORS[0], sortOrder: 0 });
const errors = reactive({ label: '' });
const preview = computed(() => ({ ...form, label: form.label.trim() || 'Name' }));

const isEdit = computed(() => PreferenceStore.isEdit);
const labelOk = computed(() => !!form.label.trim() && form.label.trim().length <= 30);
const stepDone = (key) => (key === 'details' ? labelOk.value : true);
const editing = ref(false);
const ORDER = () => (isEdit.value ? (editing.value ? ['details'] : ['overview', 'manage']) : ['details', 'review']);
const startEditing = () => { editing.value = true; wizard.go('details'); };
const stopEditing = () => { editing.value = false; wizard.go('manage'); };
const validate = () => {
    errors.label = !form.label.trim() ? 'A name is required.' : (!labelOk.value ? 'The name must be 30 characters or less.' : '');
    return labelOk.value;
};
const wizard = usePrefWizard({ order: () => ORDER(), stepDone, isEdit, onBlocked: () => validate() });
const page = wizard.page;
const saveIssues = useSaveIssues({ order: ORDER, goTo: (key) => wizard.go(key), pageOf: () => 'details', fallback: 'details', clearOn: () => form });
watch(() => form.label, () => { if (errors.label) validate(); });

const PAGE_INFO = {
    overview: { icon: 'bi-grid', bg: '#E5EEFC', fg: '#204888', title: 'The overview', hint: 'The category as it is shown.' },
    manage: { icon: 'bi-toggles', bg: '#FCE8E6', fg: '#A52E22', title: 'Manage it', hint: 'Change the category, or switch it on or off.' },
    details: { icon: 'bi-tags', bg: '#E5EEFC', fg: '#204888', title: 'The category', hint: 'Its name, sign and colour.' },
    review: { icon: 'bi-clipboard-check', bg: '#EDE7F6', fg: '#5E35B1', title: 'Review it', hint: 'Check everything, then create it.' },
};
const pages = computed(() => ORDER().map((key) => ({
    key, open: wizard.isOpen(key),
    icon: PAGE_INFO[key].icon, label: key,
    state: key === 'details' ? (errors.label ? 'bad' : (stepDone('details') ? 'ok' : '')) : '',
})));
const checks = computed(() => [
    { key: 'label', page: 'details', required: true, ok: labelOk.value, title: 'A name', detail: labelOk.value ? form.label.trim() : 'One or two words, 30 characters at most.' },
]);
const problems = computed(() => (errors.label ? [errors.label] : []));
const submitDisabled = computed(() => (isEdit.value ? !editing.value || (!!current.value && !current.value.isActive) : page.value !== 'review'));
const submitHint = computed(() => (isEdit.value ? 'Enable it first.' : 'Go through the steps first: it is created from the review.'));

const trailStatus = computed(() => (current.value?.isActive ? { label: 'active', tone: 'ok' } : { label: 'inactive', tone: 'off' }));
const trailFacts = computed(() => {
    const k = current.value;
    if (!k) return [];
    return [
        { label: 'SOS of this kind', value: k.used ? `${k.used}` : 'None yet', icon: 'bi-exclamation-octagon', dim: !k.used },
        { label: 'Order', value: `${k.sortOrder}`, icon: 'bi-sort-numeric-down' },
        { label: 'Offered', value: k.isActive ? 'Citizens can pick it' : 'Not offered', icon: 'bi-toggle-on' },
        { label: 'Changed', value: moment(k.updatedAt).fromNow(), icon: 'bi-clock-history' },
    ];
});

const openEdit = (k) => {
    id.value = k.id;
    PreferenceStore.isEdit = true;
    PreferenceStore.dialog = true;
};
const openCreate = () => {
    id.value = null;
    PreferenceStore.isEdit = false;
    PreferenceStore.dialog = true;
};
const openDialog = () => {
    editing.value = false;
    wizard.reset();
    const k = PreferenceStore.isEdit ? current.value : null;
    form.label = k?.label || '';
    form.icon = k?.icon || 'shield';
    form.color = k?.color || SOS_COLORS[0];
    form.sortOrder = k ? k.sortOrder : Math.min(999, Math.max(0, ...rows.value.map((r) => r.sortOrder)) + 10);
    errors.label = '';
};

// ---- the server
const toast = (icon, title, message) => Toast.fire({
    icon,
    html: `<div class="text-h6 text-bold text-uppercase">${title}</div><div class="text-caption">${message}</div>`,
});
const fetchData = async (opts = {}) => {
    if (!opts?.quiet) PreferenceStore.isLoadingTable = true;
    try {
        const response = await api.get('/preference/soscategory');
        rows.value = response.data;
    } catch (error) {
        console.error('Error fetching the SOS categories:', error);
        toast('error', 'error!', error.response?.data?.message || 'An error occurred while fetching the categories.');
    } finally {
        PreferenceStore.isLoadingTable = false;
    }
};
useLiveRefresh(['soscategory'], () => fetchData({ quiet: true }));
onMounted(() => fetchData());

const save = async () => {
    if (!validate()) return;
    PreferenceStore.isLoading = true;
    try {
        const response = id.value
            ? await api.post(`/preference/soscategory/${id.value}/update`, form)
            : await api.post('/preference/soscategory', form);
        PreferenceStore.dialog = false;
        PreferenceStore.isEdit = false;
        await fetchData({ quiet: true });
        toast('success', 'granted!', response.data.message);
    } catch (error) {
        console.error('Error saving the SOS category:', error);
        const refused = error.response?.data?.errors?.find((e) => e.path === 'label');
        if (refused) errors.label = refused.msg;
        saveIssues.report(error, 'An error occurred while saving the category.');
    } finally {
        PreferenceStore.isLoading = false;
    }
};

const setActive = async (category, on) => {
    PreferenceStore.isLoading = true;
    try {
        const response = await api.post(`/preference/soscategory/${category.id}/${on ? 'enable' : 'disable'}`);
        await fetchData({ quiet: true });
        toast('success', 'granted!', response.data.message);
    } catch (error) {
        console.error('Error enabling or disabling the SOS category:', error);
        toast('error', 'error!', error.response?.data?.message || 'That did not work. Try again.');
    } finally {
        PreferenceStore.isLoading = false;
    }
};
</script>

<style scoped>
.sc-pills { display: flex; flex-wrap: wrap; gap: 8px; }
.sc-pill { display: inline-flex; align-items: center; gap: 6px; padding: 7px 14px; border: 0; border-radius: 100px; font: inherit; font-size: 13px; font-weight: 700; cursor: pointer; }
.sc-pill--big { padding: 10px 20px; font-size: 14px; cursor: default; }
.sc-choices { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 6px; }
.sc-icon { display: flex; align-items: center; justify-content: center; width: 40px; height: 40px; border: 1px solid #DCE4F0; border-radius: 10px; background: #fff; color: #4C5C79; cursor: pointer; }
.sc-icon.is-on { background: var(--q-primary); border-color: var(--q-primary); color: #fff; }
.sc-swatch { display: flex; align-items: center; justify-content: center; width: 32px; height: 32px; border: 2px solid #fff; border-radius: 50%; color: #fff; cursor: pointer; }
.sc-swatch.is-on { box-shadow: 0 0 0 2px var(--q-primary); }
</style>
