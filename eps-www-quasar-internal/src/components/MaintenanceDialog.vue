<template>
    <PreferenceDialog
        :model-value="modelValue" eyebrow="maintenance" :title="title" :pages="pages" :page="page" :info="infoFor[page]"
        :checks="checks" :problems="problems" :issues="saveIssues.issues.value" :is-edit="false" :lock-hint="!stepDone(page) && page !== 'review'"
        submit-label="submit" :submit-disabled="submitDisabled" :submit-hint="submitHint"
        :loading="false" :locked="locked"
        @update:model-value="v => emit('update:modelValue', v)" @before-show="onShow" @go="wizard.go" @step="wizard.stepBy" @submit="submit"
    >
        <!-- ======================= ACTION ======================= -->
        <div v-show="page === 'action'">
            <div class="rc-block">
                <div class="rc-block-title">what do you want to do?</div>
                <div class="choice-grid choice-grid--one">
                    <div class="choice-tile" :class="{ 'is-on': kind === 'backup' }" @click="choose('backup')">
                        <q-icon name="bi-download" />
                        <span><b>Backup</b><br><small class="md-small">Download one zip file with every record and every photo in the system.</small></span>
                    </div>
                    <div class="choice-tile" :class="{ 'is-on': kind === 'restore', disabled: !canRestore }" @click="canRestore && choose('restore')">
                        <q-icon name="bi-arrow-counterclockwise" />
                        <span><b>Restore</b><br><small class="md-small">{{ canRestore ? 'Put a backup file back: overwrite the system data with it, or add to the existing data.' : 'Only a super admin can restore a backup.' }}</small></span>
                    </div>
                </div>
            </div>
        </div>

        <!-- ======================= DETAILS ======================= -->
        <div v-show="page === 'details'">
            <!-- backup -->
            <template v-if="kind === 'backup'">
                <div class="rc-block">
                    <div class="rc-block-title">what you get</div>
                    <div class="rc-facts">
                        <div v-for="row in holds" :key="row.label" class="rc-fact">
                            <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                            <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value">{{ row.value }}</span></span>
                        </div>
                    </div>
                    <div class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>It is made while people keep working, and the records in it agree with each other.</span></div>
                </div>
            </template>

            <!-- restore -->
            <template v-else-if="kind === 'restore'">
                <div class="rc-block">
                    <div class="rc-block-title">the backup file</div>
                    <!-- the dashed card: click it, or drop the file on it -->
                    <div
                        v-if="phase === 'idle'" class="md-drop" :class="{ 'md-drop--over': dragOver }" role="button" tabindex="0"
                        @click="picker && picker.click()" @keydown.enter.prevent="picker && picker.click()"
                        @dragover.prevent="dragOver = true" @dragleave.prevent="dragOver = false" @drop.prevent="onDrop"
                    >
                        <div class="md-drop-ico"><q-icon name="bi-file-earmark-zip" size="30px" /></div>
                        <div class="md-drop-title">Choose the backup file</div>
                        <div class="md-drop-hint">or drag it here. Only the .zip the system gave you.</div>
                        <span class="md-drop-btn"><q-icon name="bi-upload" size="14px" /> Browse files</span>
                        <input ref="picker" type="file" accept=".zip" class="md-drop-input" @change="onPick">
                    </div>
                    <div v-else-if="phase === 'uploading'">
                        <div class="md-text q-mb-sm">Sending and checking {{ file && file.name }}</div>
                        <q-linear-progress :value="uploadPct" rounded size="10px" color="primary" />
                        <div class="md-hint q-mt-xs">{{ Math.round(uploadPct * 100) }}%</div>
                    </div>
                    <template v-else>
                        <div class="rc-facts">
                            <div v-for="row in foundFacts" :key="row.label" class="rc-fact">
                                <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                                <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value">{{ row.value }}</span></span>
                            </div>
                        </div>
                        <div v-for="w in warnings" :key="w" class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>{{ w }}</span></div>
                        <q-btn v-if="!running" flat no-caps size="sm" color="primary" class="q-mt-sm" label="Choose another file" @click="changeFile" />
                    </template>
                </div>
                <div v-if="phase === 'ready'" class="rc-block">
                    <div class="rc-block-title">how to put it back</div>
                    <div class="choice-grid choice-grid--one">
                        <div class="choice-tile" :class="{ 'is-on': mode === 'replace' }" @click="mode = 'replace'">
                            <q-icon name="bi-arrow-repeat" />
                            <span><b>Overwrite the system data</b><br><small class="md-small">Every record in the system is replaced with the ones in the file, and its photos are written over the ones here. Anything entered after the backup was made is gone.</small></span>
                        </div>
                        <div class="choice-tile" :class="{ 'is-on': mode === 'add' }" @click="mode = 'add'">
                            <q-icon name="bi-plus-circle" />
                            <span><b>Add to the existing data</b><br><small class="md-small">Nothing in the system is changed or removed. Only the records and photos the file has and the system does not are added back, for example ones deleted by mistake.</small></span>
                        </div>
                    </div>
                    <div v-if="mode === 'add'" class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>A record counts as already there when one with the same number exists, even if it was changed since. If the file does not fit with the records here, nothing is added and you are told so.</span></div>
                </div>
            </template>
        </div>

        <!-- ======================= REVIEW ======================= -->
        <div v-show="page === 'review'">
            <!-- before it starts -->
            <template v-if="!running && progress.phase !== 'done' && progress.phase !== 'failed'">
                <div class="rc-block">
                    <div class="rc-block-title">about to {{ kind === 'restore' ? 'be restored' : 'be downloaded' }}</div>
                    <div class="rc-facts">
                        <div v-for="row in reviewFacts" :key="row.label" class="rc-fact">
                            <span class="rc-ico" :class="`rc-ico--${row.tone}`"><q-icon :name="row.icon" size="16px" /></span>
                            <span class="rc-fact-text"><span class="rc-fact-label">{{ row.label }}</span><span class="rc-fact-value">{{ row.value }}</span></span>
                            <q-space />
                            <q-btn flat no-caps size="sm" color="primary" label="Change" @click="wizard.go(row.page)" />
                        </div>
                    </div>
                </div>
                <div v-if="kind === 'backup'" class="cc-note"><q-icon name="bi-shield-lock" size="16px" /><span>The file holds personal data of citizens and staff. Keep it on an encrypted drive, keep a copy away from this server, and never email it or share it.</span></div>
                <template v-if="kind === 'restore'">
                    <div v-if="mode === 'add'" class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>Nothing that is in the system now is changed or removed: only what is missing is added. A copy of the data as it is now is saved on the server first. Everyone is held out for a short while while it runs.</span></div>
                    <div v-else class="cc-note"><q-icon name="bi-exclamation-triangle" size="16px" /><span>This replaces all the records in the system with the ones in the file: anything entered after the backup was made is gone. A copy of the data as it is now is saved on the server first. Everyone is held out for about a minute and has to sign in again.</span></div>
                    <div class="rc-block q-mt-md">
                        <div class="rc-block-title">type RESTORE to confirm</div>
                        <q-input v-model="confirmText" outlined dense placeholder="RESTORE" autocomplete="off" />
                    </div>
                </template>
            </template>

            <!-- running / finished -->
            <div v-else class="rc-block">
                <div class="rc-block-title">{{ progress.message }}</div>
                <q-linear-progress
                    :value="progress.phase === 'done' ? 1 : restoreFraction" rounded size="10px"
                    :color="progress.phase === 'failed' ? 'negative' : progress.phase === 'done' ? 'positive' : 'primary'"
                />
                <div class="md-hint q-mt-xs" v-if="progress.running">
                    {{ number(progress.rowsDone) }} of {{ number(progress.rowsTotal) }} records
                    <span v-if="progress.filesTotal">&middot; {{ number(progress.filesDone) }} of {{ number(progress.filesTotal) }} files</span>
                </div>
                <div class="md-hint q-mt-xs" v-if="progress.mode === 'add' && (progress.rowsDone || progress.filesDone)">
                    Added {{ number(progress.rowsAdded) }} records and {{ number(progress.filesAdded) }} files &middot; {{ number(progress.rowsKept) }} records and {{ number(progress.filesKept) }} files were already there.
                </div>
                <div class="md-hint md-bad q-mt-xs" v-if="progress.error">{{ progress.error }}</div>
                <div class="md-hint q-mt-xs" v-if="progress.safetyCopy">The data as it was before is kept on the server as {{ progress.safetyCopy }}.</div>
                <q-btn icon="bi-box-arrow-in-right" v-if="progress.phase === 'done'" unelevated no-caps color="primary" class="q-mt-md" label="Sign in again" @click="signInAgain" />
                <q-btn icon="bi-check-lg" v-else-if="progress.phase === 'failed'" unelevated no-caps color="primary" class="q-mt-md" label="Close" @click="close" />
            </div>
        </div>
    </PreferenceDialog>
</template>

<script setup>
import { ref, computed, onBeforeUnmount } from 'vue';
import { useQuasar } from 'quasar';
import { useRouter } from 'vue-router';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import { usePrefWizard } from 'src/composables/usePrefWizard';
import { useSaveIssues } from 'src/composables/useSaveIssues';
import PreferenceDialog from 'src/components/PreferenceDialog.vue';

// The window opened by Add on the Maintenance page, in the same shape as the other dialogs: the pages on the left (action,
// details, review), the page in the middle, and on the right what is still missing and the button that does it.
// Backup is a download the browser does by itself. Restore sends the file, shows what is in it, asks for RESTORE to be typed
// and follows the progress; the window cannot be closed while a file is sent or a restore runs.
const props = defineProps({
    modelValue: { type: Boolean, default: false },
    status: { type: Object, default: null },
});
const emit = defineEmits(['update:modelValue', 'changed']);

const $q = useQuasar();
const router = useRouter();
const authStore = useAuthStore();

const kind = ref('');              // '' | backup | restore
const started = ref(false);
const downloading = ref(false);
const phase = ref('idle');         // idle | uploading | ready   (the restore file)
const running = ref(false);
const file = ref(null);
const picker = ref(null);
const dragOver = ref(false);
const onPick = (e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; if (f) { file.value = f; upload(f); } };
const onDrop = (e) => {
    dragOver.value = false;
    const f = e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files[0];
    if (!f) return;
    if (!/\.zip$/i.test(f.name)) { fail(null, 'Choose the .zip file the system gave you.'); return; }
    file.value = f; upload(f);
};
const uploadPct = ref(0);
const uploadId = ref(null);
const found = ref(null);
const warnings = ref([]);
const confirmText = ref('');
const mode = ref('');              // '' | replace | add   (how a restore puts the backup back)
const progress = ref({});
let poll = null;

const canRestore = computed(() => !!(props.status && props.status.canRestore));
const locked = computed(() => phase.value === 'uploading' || running.value);
const title = computed(() => (kind.value === 'backup' ? 'new backup' : kind.value === 'restore' ? 'restore a backup' : 'backup or restore'));

const restoreFraction = computed(() => {
    const p = progress.value;
    if (p.phase === 'files' && p.filesTotal) return 0.5 + 0.5 * (p.filesDone / p.filesTotal);
    if (p.phase === 'database' && p.rowsTotal) return 0.5 * (p.rowsDone / p.rowsTotal);
    return 0.02;
});

const number = (n) => Number(n || 0).toLocaleString();
const size = (b) => {
    const n = Number(b || 0);
    if (n >= 1024 ** 3) return (n / 1024 ** 3).toFixed(1) + ' GB';
    if (n >= 1024 ** 2) return (n / 1024 ** 2).toFixed(1) + ' MB';
    return Math.max(1, Math.round(n / 1024)) + ' KB';
};
const when = (d) => (d ? new Date(d).toLocaleString([], { year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '');
const fail = (error, fallback) => $q.notify({ type: 'negative', message: error?.response?.data?.message || fallback });

// ---- the pages: action, then the details of what was chosen, then the review
const confirmed = computed(() => confirmText.value.trim() === 'RESTORE');
const stepDone = (key) => {
    if (key === 'action') return kind.value === 'backup' || kind.value === 'restore';
    if (key === 'details') return kind.value === 'backup' || (kind.value === 'restore' && phase.value === 'ready' && !!mode.value);
    return true;
};
const wizard = usePrefWizard({ order: () => ['action', 'details', 'review'], stepDone, isEdit: ref(false), onBlocked: () => {} });
const page = wizard.page;
// when it is refused, the reason sits on the step it belongs to (the file on Details, starting it on Review) and the steps list marks it
const saveIssues = useSaveIssues({ order: () => ['action', 'details', 'review'], goTo: key => { page.value = key; }, clearOn: () => [kind.value, mode.value, confirmText.value] });
const PAGE_INFO = computed(() => ({
    action: { icon: 'bi-hdd-stack', bg: '#E5EEFC', fg: '#204888', title: 'What to do', hint: 'Make a backup, or put one back.' },
    details: kind.value === 'restore'
        ? { icon: 'bi-file-earmark-zip', bg: '#FFF4DB', fg: '#8A5B00', title: 'The backup file', hint: 'Choose the file the system gave you, then how to put it back. It is checked before anything changes.' }
        : { icon: 'bi-download', bg: '#E5EEFC', fg: '#204888', title: 'The backup', hint: 'What goes into the file.' },
    review: { icon: 'bi-clipboard-check', bg: '#EDE7F6', fg: '#5E35B1', title: kind.value === 'restore' ? 'Confirm the restore' : 'Download it', hint: kind.value === 'restore' ? 'Check it, type RESTORE, then go.' : 'Check it, then download.' },
}));
// PreferenceDialog reads info as an object
const infoFor = computed(() => PAGE_INFO.value);
const pages = computed(() => ['action', 'details', 'review'].map(key => ({
    key, open: wizard.isOpen(key) && !locked.value,
    icon: { action: 'bi-hdd-stack', details: kind.value === 'restore' ? 'bi-file-earmark-zip' : 'bi-download', review: 'bi-clipboard-check' }[key],
    label: key,
    state: key === 'action' || key === 'details' ? (stepDone(key) ? 'ok' : '') : '',
})));
const checks = computed(() => [
    { key: 'action', page: 'action', required: true, ok: stepDone('action'), title: 'What to do', detail: kind.value ? (kind.value === 'backup' ? 'Make a backup' : 'Restore a backup') : 'Backup or restore.' },
    ...(kind.value === 'restore' ? [
        { key: 'file', page: 'details', required: true, ok: phase.value === 'ready', title: 'The backup file', detail: phase.value === 'ready' ? `Made ${when(found.value?.createdAt)}` : 'Choose the .zip file.' },
        { key: 'mode', page: 'details', required: true, ok: !!mode.value, title: 'How to put it back', detail: mode.value === 'add' ? 'Add to the existing data' : mode.value === 'replace' ? 'Overwrite the system data' : 'Overwrite the system data, or add to the existing data.' },
        { key: 'confirm', page: 'review', required: true, ok: confirmed.value, title: 'Confirmation', detail: confirmed.value ? 'RESTORE typed' : 'Type RESTORE on the last page.' },
    ] : []),
]);
const problems = computed(() => []);

const holds = computed(() => {
    const f = props.status?.files;
    const records = props.status?.database?.approxRows;
    if (!f) return [];
    return [
        { label: 'Records', value: `about ${number(records)}, from every table`, icon: 'bi-database', tone: 'blue' },
        { label: 'Evidence photos and documents', value: `${number(f.photos)} (${size(f.photoBytes)})`, icon: 'bi-images', tone: 'green' },
        { label: 'Staff profile pictures', value: `${number(f.avatars)} (${size(f.avatarBytes)})`, icon: 'bi-person-circle', tone: 'amber' },
    ];
});
const foundFacts = computed(() => (found.value ? [
    { label: 'Made on', value: when(found.value.createdAt), icon: 'bi-calendar-event', tone: 'blue' },
    { label: 'Records', value: `${number(found.value.rows)} in ${found.value.tables} tables`, icon: 'bi-database', tone: 'green' },
    { label: 'Photos and files', value: found.value.includesFiles ? `${number(found.value.photos + found.value.avatars)} (${size(found.value.fileBytes)})` : 'none in this backup', icon: 'bi-images', tone: 'amber' },
] : []));
const reviewFacts = computed(() => (kind.value === 'restore'
    ? [{ label: 'The file', value: file.value?.name || 'the backup', icon: 'bi-file-earmark-zip', tone: 'amber', page: 'details' }, ...foundFacts.value.map(r => ({ ...r, page: 'details' })),
        { label: 'How', value: mode.value === 'add' ? 'Add to the existing data; nothing here is changed' : 'Overwrite the system data with the file', icon: mode.value === 'add' ? 'bi-plus-circle' : 'bi-arrow-repeat', tone: 'purple', page: 'details' }]
    : [{ label: 'What to do', value: 'Download a backup', icon: 'bi-download', tone: 'blue', page: 'action' }, ...holds.value.map(r => ({ ...r, page: 'details' }))]));

const submitDisabled = computed(() => page.value !== 'review' || running.value || downloading.value || started.value
    || (kind.value === 'restore' && (!confirmed.value || !mode.value)) || progress.value.phase === 'done' || progress.value.phase === 'failed');
const submitHint = computed(() => (page.value !== 'review' ? 'Go through the pages first: it is done from the review.' : kind.value === 'restore' ? 'Type RESTORE to confirm.' : ''));

// ---- opening and closing
const reset = () => {
    clearInterval(poll);
    kind.value = ''; mode.value = ''; started.value = false; downloading.value = false; phase.value = 'idle'; running.value = false; file.value = null;
    uploadId.value = null; found.value = null; warnings.value = []; confirmText.value = ''; progress.value = {};
    wizard.reset();
};
const onShow = () => {
    // opened while a restore is already running (started by someone else, or before a reload): follow it
    if (props.status && props.status.restore && props.status.restore.running) { reset(); kind.value = 'restore'; follow(); wizard.go('review'); return; }
    reset();
};
const close = () => { emit('update:modelValue', false); emit('changed'); };

const choose = async (k) => {
    if (kind.value && kind.value !== k) await discardUpload();
    kind.value = k;
    wizard.go('details');
};
const discardUpload = async () => {
    if (uploadId.value) await api.delete(`/maintenance/restore/upload/${uploadId.value}`).catch(() => {});
    phase.value = 'idle'; file.value = null; uploadId.value = null; found.value = null; warnings.value = []; confirmText.value = '';
};
const changeFile = async () => { await discardUpload(); };

// ---- doing it
const submit = () => (kind.value === 'restore' ? startRestore() : download());

const download = async () => {
    saveIssues.clear();
    downloading.value = true;
    try {
        const { data } = await api.post('/maintenance/backup/ticket');
        // the browser downloads it by itself: straight to disk, however big it is
        window.location.href = `${process.env.VUE_APP_BACKEND_URL}${data.url}`;
        started.value = true;
        // the window is done: the download goes on in the browser
        emit('update:modelValue', false);
        $q.notify({ type: 'positive', message: 'Making the backup. The download starts as soon as it is ready.' });
        setTimeout(() => { downloading.value = false; emit('changed'); }, 15000);
        setTimeout(() => emit('changed'), 60000);
    } catch (error) {
        downloading.value = false;
        saveIssues.report(error, 'The backup could not be started.', 'review');
    }
};

const upload = async (f) => {
    if (!f) return;
    saveIssues.clear();
    phase.value = 'uploading';
    uploadPct.value = 0;
    const body = new FormData();
    body.append('file', f);
    try {
        const { data } = await api.post('/maintenance/restore/upload', body, {
            timeout: 0, onUploadProgress: (e) => { if (e.total) uploadPct.value = e.loaded / e.total; },
        });
        uploadId.value = data.uploadId; found.value = data.summary; warnings.value = data.warnings || [];
        confirmText.value = ''; phase.value = 'ready';
    } catch (error) {
        saveIssues.report(error, 'The file could not be sent.', 'details');
        phase.value = 'idle'; file.value = null;
    }
};

const startRestore = async () => {
    if (!confirmed.value || !mode.value) return;
    saveIssues.clear();
    try {
        await api.post('/maintenance/restore/start', { uploadId: uploadId.value, confirm: 'RESTORE', mode: mode.value });
        follow();
    } catch (error) {
        saveIssues.report(error, 'The restore could not start.', 'review');
    }
};

const follow = () => {
    running.value = true;
    progress.value = { running: true, phase: 'checking', message: 'Starting' };
    clearInterval(poll);
    let misses = 0;
    const finish = (p) => { clearInterval(poll); running.value = false; progress.value = p; };
    poll = setInterval(async () => {
        try {
            const { data } = await api.get('/maintenance/restore/progress');
            misses = 0;
            progress.value = data;
            if (!data.running) finish(data);
        } catch (error) {
            // the account itself may not exist in the restored data: the session ends. The restore did run.
            const code = error?.response?.status;
            if (code === 401 || code === 403) { finish({ running: false, phase: 'done', message: 'The backup is restored. Your session has ended: sign in again.' }); return; }
            if (++misses > 20) finish({ running: false, phase: 'failed', message: 'Lost contact with the server.', error: 'Close this window and reload the page to see how far it got.' });
        }
    }, 1500);
};

const signInAgain = async () => {
    await authStore.logout();
    router.push('/');
};

onBeforeUnmount(() => clearInterval(poll));
</script>

<style scoped>
.md-drop { position: relative; display: flex; flex-direction: column; align-items: center; gap: 6px; padding: 38px 20px; border: 2px dashed #C9D4E5; border-radius: 14px; background: #F9FBFE; text-align: center; cursor: pointer; transition: border-color .15s, background .15s; }
.md-drop:hover, .md-drop:focus-visible, .md-drop--over { border-color: var(--q-primary); background: #F2F7FF; outline: none; }
.md-drop-ico { display: flex; align-items: center; justify-content: center; width: 64px; height: 64px; margin-bottom: 4px; border-radius: 50%; background: #E5EEFC; color: #204888; }
.md-drop-title { font-size: 16px; font-weight: 700; color: #16233A; }
.md-drop-hint { font-size: 12.5px; color: #8493AC; }
.md-drop-btn { display: inline-flex; align-items: center; gap: 6px; margin-top: 10px; padding: 7px 16px; border: 1px solid #C9D4E5; border-radius: 99px; background: #fff; font-size: 12.5px; font-weight: 600; color: var(--q-primary); }
.md-drop-input { position: absolute; width: 0; height: 0; opacity: 0; pointer-events: none; }
.md-small { color: #6B7A99; text-transform: none; letter-spacing: 0; font-size: 12px; }
.md-text { font-size: 13.5px; line-height: 1.6; color: #16233A; }
.md-hint { font-size: 12px; color: #8493AC; }
.md-bad { color: #C10015; }
</style>
