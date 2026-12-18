<template>
    <q-dialog persistent :model-value="modelValue" class="dialog dialog--wide" @update:model-value="v => emit('update:modelValue', v)" @before-show="onShow">
        <q-card>
            <q-card-section class="row items-center no-wrap">
                <div>
                    <div class="text-caption">maintenance</div>
                    <div class="text-h5 text-uppercase">{{ title }}</div>
                    <div class="rc-hero-badges">
                        <span class="rc-hero-pill" :class="{ 'rc-hero-pill--on': step === 'choose' }">choose</span>
                        <span v-if="step !== 'choose'" class="rc-hero-pill rc-hero-pill--on">{{ step === 'backup' ? 'download a backup' : 'restore from a backup' }}</span>
                    </div>
                </div>
                <q-space />
                <q-btn v-if="!locked" unelevated round flat icon="bi-x-circle" v-close-popup />
            </q-card-section>

            <q-card-section class="col scroll md-body">
                <!-- ---------------------------------------------------------------- 1: choose -->
                <div v-if="step === 'choose'" class="md-choose">
                    <div class="md-lead">What do you want to do?</div>
                    <div class="md-tiles">
                        <button type="button" class="md-tile" @click="step = 'backup'">
                            <span class="md-tile-ico"><q-icon name="bi-download" size="26px" /></span>
                            <span class="md-tile-title">Backup</span>
                            <span class="md-tile-text">Download one zip file with every record and every photo in the system. It is made while people keep working.</span>
                            <span class="md-tile-tag">super admin and admin</span>
                        </button>
                        <button type="button" class="md-tile md-tile--warn" :disabled="!canRestore" @click="step = 'restore'">
                            <span class="md-tile-ico"><q-icon name="bi-arrow-counterclockwise" size="26px" /></span>
                            <span class="md-tile-title">Restore</span>
                            <span class="md-tile-text">Put a backup file back. All the records in the system are replaced with the ones in the file.</span>
                            <span class="md-tile-tag">{{ canRestore ? 'super admin only' : 'only a super admin can restore' }}</span>
                        </button>
                    </div>
                </div>

                <!-- ---------------------------------------------------------------- 2: backup -->
                <div v-else-if="step === 'backup'" class="md-narrow">
                    <div class="rc-block">
                        <div class="rc-block-title"><q-icon name="bi-download" /> what you get</div>
                        <div class="md-text">
                            One zip file with <b>every record</b> in the system (feedback, accounts, discussions, surveys, settings, history)
                            and <b>every photo and document</b> that was uploaded. <span v-if="status && status.files">Right now that is about
                            {{ number(status.database.approxRows) }} records and {{ number(status.files.photos + status.files.avatars) }} files ({{ size(status.files.photoBytes + status.files.avatarBytes) }}).</span>
                        </div>
                    </div>
                    <div class="cc-note"><q-icon name="bi-shield-lock" size="16px" /><span>The file holds personal data of citizens and staff. Keep it on an encrypted drive or in a place only administrators can reach, and keep a copy away from this server. Never email it or share it.</span></div>
                    <div v-if="started" class="cc-note"><q-icon name="bi-hourglass-split" size="16px" /><span>Making the backup. The download starts as soon as it is ready: the browser shows its progress. You can close this window.</span></div>
                </div>

                <!-- ---------------------------------------------------------------- 3: restore -->
                <div v-else class="md-narrow">
                    <!-- choose the file -->
                    <template v-if="phase === 'idle'">
                        <div class="rc-block">
                            <div class="rc-block-title"><q-icon name="bi-exclamation-triangle" /> read this first</div>
                            <div class="md-text">
                                A restore <b>replaces all the records in the system</b> with the ones in the file: anything entered after the backup was made is gone.
                                A copy of the data as it is now is saved on the server first. Photos in the file are put back; photos that are not in it stay.
                            </div>
                        </div>
                        <q-file v-model="file" outlined dense accept=".zip" label="Choose the backup (.zip)" @update:model-value="upload">
                            <template #prepend><q-icon name="bi-file-earmark-zip" size="18px" /></template>
                        </q-file>
                    </template>

                    <!-- sending and checking -->
                    <div v-else-if="phase === 'uploading'" class="rc-block">
                        <div class="rc-block-title"><q-icon name="bi-cloud-arrow-up" /> sending and checking {{ file && file.name }}</div>
                        <q-linear-progress :value="uploadPct" rounded size="10px" color="primary" />
                        <div class="md-hint q-mt-xs">{{ Math.round(uploadPct * 100) }}%</div>
                    </div>

                    <!-- what is in it, and the confirmation -->
                    <template v-else-if="phase === 'ready'">
                        <div class="rc-block">
                            <div class="rc-block-title"><q-icon name="bi-file-earmark-zip" /> what is in the file</div>
                            <div class="rc-kv">
                                <span>Made on</span><span>{{ when(found.createdAt) }}</span>
                                <span>Records</span><span>{{ number(found.rows) }} in {{ found.tables }} tables</span>
                                <span>Photos and files</span><span>{{ found.includesFiles ? number(found.photos + found.avatars) + ' (' + size(found.fileBytes) + ')' : 'none in this backup' }}</span>
                            </div>
                        </div>
                        <div v-for="w in warnings" :key="w" class="cc-note"><q-icon name="bi-info-circle" size="16px" /><span>{{ w }}</span></div>
                        <div class="cc-note"><q-icon name="bi-people" size="16px" /><span>Everyone is held out while it runs (about a minute) and has to sign in again afterwards.</span></div>
                        <div class="md-text q-mt-md">Type <b>RESTORE</b> to confirm.</div>
                        <q-input v-model="confirmText" outlined dense placeholder="RESTORE" autocomplete="off" @keyup.enter="startRestore" />
                    </template>

                    <!-- running / finished -->
                    <div v-else class="rc-block">
                        <div class="rc-block-title"><q-icon :name="progress.phase === 'done' ? 'bi-check-circle' : progress.phase === 'failed' ? 'bi-x-circle' : 'bi-arrow-repeat'" /> {{ progress.message }}</div>
                        <q-linear-progress
                            :value="progress.phase === 'done' ? 1 : restoreFraction" rounded size="10px"
                            :color="progress.phase === 'failed' ? 'negative' : progress.phase === 'done' ? 'positive' : 'primary'"
                        />
                        <div class="md-hint q-mt-xs" v-if="progress.running">
                            {{ number(progress.rowsDone) }} of {{ number(progress.rowsTotal) }} records
                            <span v-if="progress.filesTotal">&middot; {{ number(progress.filesDone) }} of {{ number(progress.filesTotal) }} files</span>
                        </div>
                        <div class="md-hint md-bad q-mt-xs" v-if="progress.error">{{ progress.error }}</div>
                        <div class="md-hint q-mt-xs" v-if="progress.safetyCopy">The data as it was before is kept on the server as {{ progress.safetyCopy }}.</div>
                    </div>
                </div>
            </q-card-section>

            <q-card-actions>
                <q-btn v-if="step !== 'choose' && !locked && phase !== 'done'" flat no-caps color="grey-8" icon="bi-arrow-left" label="Back" @click="back" />
                <q-space />
                <q-btn v-if="step === 'backup'" unelevated no-caps color="primary" icon="bi-download" label="Download backup" :loading="downloading" @click="download" />
                <template v-else-if="step === 'restore'">
                    <q-btn v-if="phase === 'ready'" unelevated no-caps color="negative" icon="bi-arrow-counterclockwise" label="Restore now" :disable="confirmText.trim() !== 'RESTORE'" @click="startRestore" />
                    <q-btn v-else-if="phase === 'running' && progress.phase === 'done'" unelevated no-caps color="primary" label="Sign in again" @click="signInAgain" />
                    <q-btn v-else-if="phase === 'running' && progress.phase === 'failed'" unelevated no-caps color="primary" label="Close" @click="close" />
                </template>
            </q-card-actions>
        </q-card>
    </q-dialog>
</template>

<script setup>
import { ref, computed, onBeforeUnmount } from 'vue';
import { useQuasar } from 'quasar';
import { useRouter } from 'vue-router';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';

// The window opened by Add on the Maintenance page: choose Backup or Restore, then do it. Backup is one button (the browser
// downloads the zip by itself); Restore sends the file, shows what is in it, asks for RESTORE to be typed, and follows the
// progress. It cannot be closed while a file is being sent or a restore is running.
const props = defineProps({
    modelValue: { type: Boolean, default: false },
    status: { type: Object, default: null },
});
const emit = defineEmits(['update:modelValue', 'changed']);

const $q = useQuasar();
const router = useRouter();
const authStore = useAuthStore();

const step = ref('choose');        // choose | backup | restore
const downloading = ref(false);
const started = ref(false);
const phase = ref('idle');         // idle | uploading | ready | running
const file = ref(null);
const uploadPct = ref(0);
const uploadId = ref(null);
const found = ref(null);
const warnings = ref([]);
const confirmText = ref('');
const progress = ref({});
let poll = null;

const canRestore = computed(() => !!(props.status && props.status.canRestore));
const locked = computed(() => phase.value === 'uploading' || (phase.value === 'running' && progress.value.running !== false));
const title = computed(() => (step.value === 'backup' ? 'new backup' : step.value === 'restore' ? 'restore a backup' : 'backup or restore'));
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

const onShow = () => {
    // opened while a restore is already running (started by someone else, or before a reload): follow it
    if (props.status && props.status.restore && props.status.restore.running) { step.value = 'restore'; follow(); return; }
    reset();
};

const reset = () => {
    clearInterval(poll);
    step.value = 'choose'; phase.value = 'idle'; file.value = null; uploadId.value = null; found.value = null;
    warnings.value = []; confirmText.value = ''; started.value = false; downloading.value = false; progress.value = {};
};
const back = async () => {
    if (phase.value === 'ready' && uploadId.value) await api.delete(`/maintenance/restore/upload/${uploadId.value}`).catch(() => {});
    reset();
};
const close = () => { emit('update:modelValue', false); emit('changed'); };

// ---------------------------------------------------------------- backup
const download = async () => {
    downloading.value = true;
    try {
        const { data } = await api.post('/maintenance/backup/ticket');
        window.location.href = `${process.env.VUE_APP_BACKEND_URL}${data.url}`;
        started.value = true;
        setTimeout(() => { downloading.value = false; emit('changed'); }, 15000);
        setTimeout(() => emit('changed'), 60000);
    } catch (error) {
        downloading.value = false;
        fail(error, 'The backup could not be started.');
    }
};

// ---------------------------------------------------------------- restore
const upload = async (f) => {
    if (!f) return;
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
        fail(error, 'The file could not be sent.');
        phase.value = 'idle'; file.value = null;
    }
};

const startRestore = async () => {
    if (confirmText.value.trim() !== 'RESTORE') return;
    try {
        await api.post('/maintenance/restore/start', { uploadId: uploadId.value, confirm: 'RESTORE' });
        follow();
    } catch (error) {
        fail(error, 'The restore could not start.');
    }
};

const follow = () => {
    phase.value = 'running';
    progress.value = { running: true, phase: 'checking', message: 'Starting' };
    clearInterval(poll);
    let misses = 0;
    poll = setInterval(async () => {
        try {
            const { data } = await api.get('/maintenance/restore/progress');
            misses = 0;
            progress.value = data;
            if (!data.running) clearInterval(poll);
        } catch (error) {
            // the account itself may not exist in the restored data: the session ends. The restore did run.
            const code = error?.response?.status;
            if (code === 401 || code === 403) { clearInterval(poll); progress.value = { running: false, phase: 'done', message: 'The backup is restored. Your session has ended: sign in again.' }; return; }
            if (++misses > 20) { clearInterval(poll); progress.value = { running: false, phase: 'failed', message: 'Lost contact with the server.', error: 'Close this window and reload the page to see how far it got.' }; }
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
.md-body { padding: 24px !important; background: #F6F9FC; }
.md-narrow { max-width: 680px; margin: 0 auto; }
.md-lead { font-size: 13px; text-transform: uppercase; letter-spacing: .06em; color: #8493AC; font-weight: 700; margin-bottom: 12px; text-align: center; }
.md-choose { max-width: 820px; margin: 0 auto; padding-top: 12px; }
.md-tiles { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 16px; }
.md-tile {
    display: flex; flex-direction: column; align-items: flex-start; gap: 8px; text-align: left;
    padding: 20px 22px; border: 1px solid #D6DEEA; border-radius: 14px; background: #fff; cursor: pointer; font-family: inherit;
    transition: border-color .15s, box-shadow .15s, transform .15s;
}
.md-tile:hover:not(:disabled) { border-color: var(--q-primary); box-shadow: 0 6px 18px rgba(32, 72, 136, .12); transform: translateY(-1px); }
.md-tile:disabled { opacity: .55; cursor: not-allowed; }
.md-tile-ico { width: 48px; height: 48px; border-radius: 12px; display: inline-flex; align-items: center; justify-content: center; background: #E5EEFC; color: #204888; }
.md-tile--warn .md-tile-ico { background: #FFF4DB; color: #8A5B00; }
.md-tile-title { font-size: 20px; font-weight: 700; color: #16233A; }
.md-tile-text { font-size: 13px; line-height: 1.5; color: #4C5C79; }
.md-tile-tag { margin-top: 4px; font-size: 11px; letter-spacing: .05em; text-transform: uppercase; color: #8493AC; }
.md-text { font-size: 13.5px; line-height: 1.6; color: #16233A; }
.md-hint { font-size: 12px; color: #8493AC; }
.md-bad { color: #C10015; }
</style>
