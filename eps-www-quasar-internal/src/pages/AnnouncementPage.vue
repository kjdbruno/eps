<template>
    <div>
        <div class="sticky-header q-pb-md">
            <div class="rc-header pref-header" style="margin-bottom: 0;">
                <div>
                    <div class="rc-eyebrow">for the citizens</div>
                    <div class="text-h5 text-capitalize">announcements</div>
                </div>
            </div>
        </div>

        <div class="rc-shell">
            <div class="rc-main">
                <div class="ov-title">what has been announced</div>
                <div class="ov-kpi-grid q-mb-lg">
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-megaphone" size="16px" /> announcements</div><div class="ov-kpi-value">{{ rows.length }}</div><div class="ov-kpi-sub">in all</div></div>
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-eye" size="16px" /> published</div><div class="ov-kpi-value">{{ published.length }}</div><div class="ov-kpi-sub">the citizens see these</div></div>
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-eye-slash" size="16px" /> hidden</div><div class="ov-kpi-value">{{ rows.length - published.length }}</div><div class="ov-kpi-sub">kept for the staff</div></div>
                    <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-heart" size="16px" /> hearts</div><div class="ov-kpi-value">{{ hearts }}</div><div class="ov-kpi-sub">given by citizens</div></div>
                </div>

                <div v-if="filtered.length" class="an-grid">
                    <AnnouncementCard v-for="a in filtered" :key="a.id" :item="a" @open="openEdit" />
                </div>
                <EmptyState v-else-if="!loading" icon="bi-megaphone" title="No announcements here" hint="Press Add to write one, or change the search and filters." />
            </div>

            <PreferenceRail
                title="announcements" :shown="filtered.length" :total="rows.length"
                v-model:search="search" placeholder="Search title, text or place..."
                :filters="STATUS_FILTERS" v-model:filter="statusFilter"
                :filters2="KIND_FILTERS" v-model:filter2="kindFilter" filters2-label="kind"
                :loading="loading" icon="bi-megaphone" @add="openCreate"
            >
                <div
                    v-for="a in filtered" :key="a.id" class="rc-item rc-item--click"
                    :style="{ borderLeftColor: a.isActive ? 'var(--q-positive)' : '#C6C9CF' }" @click="openEdit(a)"
                >
                    <div class="row items-center justify-between no-wrap">
                        <div class="text-caption text-weight-bold text-uppercase ellipsis">{{ a.title }}</div>
                        <span class="rc-pill q-ml-xs" :class="a.isActive ? 'rc-pill--ok' : 'rc-pill--off'">{{ a.isActive ? 'published' : 'hidden' }}</span>
                    </div>
                    <div class="row items-center no-wrap q-mt-xs">
                        <div class="text-caption text-grey ellipsis">{{ kindOf(a.category).label }} &middot; {{ moment(a.createdAt).fromNow() }}</div>
                        <q-space />
                        <span class="text-caption text-grey no-wrap"><q-icon name="bi-heart-fill" size="11px" color="negative" /> {{ a.likeCount }}</span>
                    </div>
                </div>
            </PreferenceRail>
        </div>

        <PreferenceDialog
            v-model="dialog" eyebrow="announcement" :title="isEdit ? (editing ? 'modify announcement' : 'announcement') : 'new announcement'"
            :pages="pages" :page="page" :info="PAGE_INFO[page]" :checks="checks" :problems="problems" :issues="saveIssues.issues.value"
            :is-edit="isEdit" :readonly="isEdit && !editing" :lock-hint="!isEdit && !stepDone(page) && page !== 'review'"
            :submit-label="isEdit ? 'save' : (form.publish ? 'publish' : 'save hidden')"
            :submit-disabled="submitDisabled" :submit-hint="submitHint" :loading="saving"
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
                    v-if="current" module="announcement" :entity-id="current.id" :created-at="current.createdAt" icon="bi-megaphone"
                    :headline="current.title" :subline="kindOf(current.category).label" :status="trailStatus" :facts="trailFacts"
                    link-text="Change it, publish or hide it in" @manage="wizard.go('manage')"
                />
            </template>

            <div v-if="isEdit && page === 'overview' && current" class="rc-block">
                <div class="an-look">
                    <AnnouncementCard :item="current" :clickable="false" />
                    <div class="an-text">{{ current.body }}</div>
                </div>
            </div>

            <div v-if="isEdit && page === 'manage' && current">
                <ManageActions title="What would you like to do with this announcement?" :actions="actions" @pick="pick" />
            </div>

            <div v-show="page === 'details'" class="rc-block">
                <div class="rc-block-title">what to announce</div>
                <div class="rc-cap" :class="{ 'rc-cap--bad': tried && !titleOk }">{{ tried && !titleOk ? 'a title is required' : 'title' }}</div>
                <q-input v-model="form.title" dense outlined maxlength="150" counter hide-bottom-space />

                <div class="rc-cap q-mt-md">kind</div>
                <div class="row items-center q-gutter-xs">
                    <q-btn
                        v-for="k in ANNOUNCEMENT_KINDS" :key="k.value" no-caps unelevated size="sm" :icon="k.icon" :label="k.label"
                        class="an-chip" :class="{ 'an-chip--active': form.category === k.value }" @click="form.category = k.value"
                    />
                </div>

                <div class="pf-grid pf-grid--2 q-mt-md">
                    <div>
                        <div class="rc-cap" :class="{ 'rc-cap--bad': !dateOk }">{{ dateOk ? 'date it happens (optional)' : 'the date is not valid' }}</div>
                        <DateInput v-model="form.eventDate" :error="!dateOk" />
                    </div>
                    <div>
                        <div class="rc-cap">place (optional)</div>
                        <q-input v-model="form.place" dense outlined maxlength="120" hide-bottom-space />
                    </div>
                </div>

                <div class="rc-cap q-mt-md" :class="{ 'rc-cap--bad': tried && !textOk }">{{ tried && !textOk ? 'write what it is about' : 'what it says' }}</div>
                <q-input v-model="form.body" type="textarea" outlined maxlength="5000" counter rows="7" hide-bottom-space />
            </div>

            <div v-show="page === 'photo'" class="rc-block">
                <div class="rc-block-title">photo</div>
                <FileDrop
                    v-model="files" :multiple="false" accept="image/*" :show-list="false"
                    title="Drag & drop a photo here" hint="JPG, PNG, WEBP or HEIC, up to 8 MB"
                />
                <div v-if="shownPhoto" class="an-preview">
                    <img :src="shownPhoto" alt="">
                    <q-btn unelevated no-caps size="sm" color="white" text-color="negative" icon="bi-trash3" label="Remove photo" @click="removePhoto" />
                </div>
                <div class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>A wide photo (about 3 by 2) fills the card best. Use only pictures the City is allowed to publish: everyone can see it.</span></div>
            </div>

            <div v-if="page === 'review'" class="rc-block">
                <div class="rc-block-title">as the citizens will see it</div>
                <div class="an-look">
                    <AnnouncementCard :item="draft" :preview="previewUrl" :clickable="false" />
                    <div class="an-text">{{ form.body }}</div>
                </div>
                <q-toggle v-model="form.publish" label="Publish now" class="q-mt-md" />
                <div class="cc-note">
                    <q-icon :name="form.publish ? 'bi-bell' : 'bi-eye-slash'" size="16px" />
                    <span v-if="form.publish">Publishing sends a notification to every citizen with an account. It is sent once.</span>
                    <span v-else>It is kept hidden. Citizens are notified the first time you publish it.</span>
                </div>
            </div>
        </PreferenceDialog>
    </div>
</template>

<script setup>
import { ref, reactive, computed, watch, onMounted, onBeforeUnmount } from 'vue';
import moment from 'moment';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import { api } from 'src/boot/axios';
import { Toast } from 'src/boot/sweetalert';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { usePrefWizard } from 'src/composables/usePrefWizard';
import { useSaveIssues } from 'src/composables/useSaveIssues';
import { ANNOUNCEMENT_KINDS } from 'src/utils/announcementKinds';
import PreferenceRail from 'src/components/PreferenceRail.vue';
import PreferenceDialog from 'src/components/PreferenceDialog.vue';
import ManageActions from 'src/components/ManageActions.vue';
import RecordTrail from 'src/components/RecordTrail.vue';
import EmptyState from 'src/components/EmptyState.vue';
import DateInput from 'src/components/DateInput.vue';
import FileDrop from 'src/components/FileDrop.vue';
import AnnouncementCard from 'src/components/AnnouncementCard.vue';

const rows = ref([]);
const loading = ref(true);
const search = ref('');
const statusFilter = ref('all');
const kindFilter = ref('all');
const STATUS_FILTERS = [{ value: 'all', label: 'All' }, { value: 'published', label: 'Published' }, { value: 'hidden', label: 'Hidden' }];
const KIND_FILTERS = [{ value: 'all', label: 'All' }, ...ANNOUNCEMENT_KINDS.map(k => ({ value: k.value, label: k.label }))];
const kindOf = (value) => ANNOUNCEMENT_KINDS.find(k => k.value === value) || ANNOUNCEMENT_KINDS[0];

const published = computed(() => rows.value.filter(a => a.isActive));
const hearts = computed(() => rows.value.reduce((sum, a) => sum + (a.likeCount || 0), 0));
const filtered = computed(() => {
    const term = search.value.trim().toLowerCase();
    return rows.value.filter(a => {
        if (statusFilter.value === 'published' && !a.isActive) return false;
        if (statusFilter.value === 'hidden' && a.isActive) return false;
        if (kindFilter.value !== 'all' && a.category !== kindFilter.value) return false;
        return !term || [a.title, a.body, a.place].some(v => String(v || '').toLowerCase().includes(term));
    });
});

const fetchData = async ({ quiet = false } = {}) => {
    if (!quiet) loading.value = true;
    try {
        const { data } = await api.get('/announcement', { params: { limit: 100 } });
        rows.value = data.data;
    } catch (error) {
        Toast.fire({ icon: 'error', title: error.response?.data?.message || 'The announcements could not be loaded.' });
    } finally {
        loading.value = false;
    }
};
useLiveRefresh(['announcement'], () => fetchData({ quiet: true }));
onMounted(fetchData);

// ---- the dialog
const dialog = ref(false);
const saving = ref(false);
const editing = ref(false);
const id = ref(null);
const current = computed(() => rows.value.find(a => a.id === id.value) || null);
const isEdit = computed(() => id.value !== null);
const blank = () => ({ title: '', category: 'news', eventDate: '', place: '', body: '', publish: true });
const form = reactive(blank());
const tried = ref(false);
const files = ref([]);
const removeSaved = ref(false);
const previewUrl = ref('');

// the picture picked, as an address the page can show
const clearPreview = () => { if (previewUrl.value) URL.revokeObjectURL(previewUrl.value); previewUrl.value = ''; };
watch(files, (list) => {
    clearPreview();
    if (list[0]) { previewUrl.value = URL.createObjectURL(list[0]); removeSaved.value = false; }
});
onBeforeUnmount(clearPreview);
const savedPhoto = computed(() => (current.value?.image && !removeSaved.value ? `${process.env.VUE_APP_BACKEND_URL}${current.value.image}` : ''));
const shownPhoto = computed(() => previewUrl.value || savedPhoto.value);
const removePhoto = () => {
    if (files.value.length) files.value = [];
    else removeSaved.value = true;
};

const titleOk = computed(() => !!form.title.trim());
const textOk = computed(() => !!form.body.trim());
const dateOk = computed(() => !form.eventDate || moment(form.eventDate, 'YYYY-MM-DD', true).isValid());
const stepDone = (key) => (key === 'details' ? titleOk.value && textOk.value && dateOk.value : true);
const ORDER = () => (isEdit.value ? (editing.value ? ['details', 'photo'] : ['overview', 'manage']) : ['details', 'photo', 'review']);
const wizard = usePrefWizard({ order: () => ORDER(), stepDone, isEdit, onBlocked: () => { tried.value = true; } });
const page = wizard.page;
const saveIssues = useSaveIssues({ order: ORDER, goTo: key => wizard.go(key), pageOf: () => 'details', fallback: 'details', clearOn: () => form });

const PAGE_INFO = {
    overview: { icon: 'bi-grid', bg: '#E5EEFC', fg: '#204888', title: 'The announcement', hint: 'As the citizens see it.' },
    manage: { icon: 'bi-toggles', bg: '#FCE8E6', fg: '#A52E22', title: 'Manage it', hint: 'Change it, publish it or hide it.' },
    details: { icon: 'bi-pencil', bg: '#E5EEFC', fg: '#204888', title: 'What to announce', hint: 'The title and what it says.' },
    photo: { icon: 'bi-image', bg: '#E4F6EA', fg: '#1C6B35', title: 'The photo', hint: 'Optional, shown at the top of the card.' },
    review: { icon: 'bi-clipboard-check', bg: '#EDE7F6', fg: '#5E35B1', title: 'Review it', hint: 'Check it, then publish it.' },
};
const ICONS = { overview: 'bi-grid', manage: 'bi-toggles', details: 'bi-pencil', photo: 'bi-image', review: 'bi-clipboard-check' };
const pages = computed(() => ORDER().map(key => ({
    key, open: wizard.isOpen(key), icon: ICONS[key], label: key,
    state: key === 'details' ? (stepDone('details') ? 'ok' : (tried.value ? 'bad' : '')) : (key === 'photo' && shownPhoto.value ? 'ok' : ''),
})));
const checks = computed(() => [
    { key: 'title', page: 'details', required: true, ok: titleOk.value, title: 'The title', detail: titleOk.value ? form.title.trim() : 'A short headline.' },
    { key: 'body', page: 'details', required: true, ok: textOk.value, title: 'The text', detail: textOk.value ? 'Written.' : 'What the announcement says.' },
    { key: 'photo', page: 'photo', required: false, ok: !!shownPhoto.value, title: 'The photo', detail: shownPhoto.value ? 'Added.' : 'Optional.' },
]);
const problems = computed(() => (tried.value && !stepDone('details') ? ['Give a title and write what it is about.'] : []));
const submitDisabled = computed(() => (isEdit.value ? !editing.value : page.value !== 'review'));
const submitHint = computed(() => (isEdit.value ? 'Press Modify first.' : 'Go through the steps first.'));
const draft = computed(() => ({
    title: form.title, category: form.category, place: form.place, eventDate: dateOk.value ? form.eventDate : '',
    image: '', isActive: form.publish, likeCount: 0,
}));

const fill = (a) => {
    Object.assign(form, blank(), a ? { title: a.title, category: a.category, eventDate: a.eventDate || '', place: a.place || '', body: a.body } : {});
    files.value = [];
    removeSaved.value = false;
    tried.value = false;
    saveIssues.clear();
};
const open = (a) => {
    id.value = a ? a.id : null;
    editing.value = false;
    fill(a);
    wizard.reset();
    dialog.value = true;
};
const openEdit = (a) => open(a);
const openCreate = () => open(null);
const startEditing = () => { fill(current.value); editing.value = true; wizard.go('details'); };
const stopEditing = () => { editing.value = false; wizard.go('manage'); };

const actions = computed(() => (current.value ? [
    { key: 'modify', label: 'Modify the announcement', hint: 'Change the words or the photo. Citizens are not notified again.', icon: 'bi-pencil-square', bg: '#E5EEFC', color: '#204888' },
    current.value.isActive
        ? { key: 'disable', label: 'Hide this announcement', hint: 'Citizens stop seeing it. It stays on file.', icon: 'bi-eye-slash', bg: '#FCE8E6', color: '#C0392B' }
        : { key: 'enable', label: 'Publish this announcement', hint: 'Show it to citizens. They are notified if they never were.', icon: 'bi-send', bg: '#E4F6EA', color: '#1C8A3B' },
] : []));

const pick = async (key) => {
    if (key === 'modify') return startEditing();
    const on = key === 'enable';
    const result = await Swal.fire({
        title: 'Confirm', html: on ? 'Publish this announcement to the citizens?' : 'Hide this announcement from the citizens?',
        icon: on ? 'question' : 'warning', showCancelButton: true, confirmButtonText: 'confirm', cancelButtonText: 'cancel', reverseButtons: true,
    });
    if (!result.isConfirmed) return;
    saving.value = true;
    try {
        const { data } = await api.post(`/announcement/${id.value}/${key}`);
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
    const body = new FormData();
    for (const key of ['title', 'category', 'eventDate', 'place', 'body']) body.append(key, form[key] || '');
    if (files.value[0]) body.append('image', files.value[0]);
    if (isEdit.value) body.append('removeImage', String(removeSaved.value));
    else body.append('isActive', String(form.publish));
    saving.value = true;
    try {
        const { data } = await api.post(isEdit.value ? `/announcement/${id.value}/update` : '/announcement', body);
        dialog.value = false;
        await fetchData({ quiet: true });
        Toast.fire({ icon: 'success', title: data.message });
    } catch (error) {
        saveIssues.report(error, 'The announcement could not be saved.');
    } finally {
        saving.value = false;
    }
};

const trailStatus = computed(() => (current.value?.isActive ? { label: 'published', tone: 'ok' } : { label: 'hidden', tone: 'off' }));
const trailFacts = computed(() => (current.value ? [
    { label: 'Hearts', value: String(current.value.likeCount || 0), icon: 'bi-heart' },
    { label: 'Added', value: moment(current.value.createdAt).format('MMM D, YYYY'), icon: 'bi-clock' },
    { label: 'Date', value: current.value.eventDate ? moment(current.value.eventDate).format('MMM D, YYYY') : 'None', icon: 'bi-calendar-event' },
    { label: 'Place', value: current.value.place || 'None', icon: 'bi-geo-alt' },
] : []));
</script>

<style scoped>
@media (min-width: 1201px) { .pref-header { padding-right: 396px; } }
.an-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(250px, 1fr)); gap: 16px; }
.an-look { display: flex; flex-wrap: wrap; gap: 18px; align-items: flex-start; }
.an-look > .an-card { flex: 0 1 300px; }
.an-text { flex: 1 1 220px; min-width: 0; white-space: pre-line; font-size: 13.5px; line-height: 1.6; color: #4C5C79; overflow-wrap: anywhere; }
.an-chip { background: #fff; color: #4C5C79; border: 1px solid #DCE4F0; padding: 0 12px; }
.an-chip--active { background: var(--q-primary); color: #fff; border-color: var(--q-primary); }
.an-preview { position: relative; margin-top: 12px; border-radius: 16px; overflow: hidden; max-width: 420px; }
.an-preview img { display: block; width: 100%; aspect-ratio: 3 / 2; object-fit: cover; }
.an-preview .q-btn { position: absolute; right: 10px; bottom: 10px; }
</style>
