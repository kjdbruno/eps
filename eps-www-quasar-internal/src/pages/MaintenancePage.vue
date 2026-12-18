<template>
    <div class="mt-page">
        <div class="q-mb-md">
            <div class="rp-eyebrow">maintenance &middot; backup and restore</div>
            <div class="text-h5">Keep the data safe</div>
        </div>

        <!-- the daily reminder, as a bar -->
        <q-banner v-if="status && status.overdue" rounded class="mt-banner q-mb-md">
            <template #avatar><q-icon name="bi-exclamation-triangle" color="warning" /></template>
            <span v-if="status.lastBackup">The last backup was made {{ ago(status.lastBackup.at) }}.</span>
            <span v-else>No backup has been made yet.</span>
            Download a new one now, and keep it away from this computer too.
        </q-banner>

        <div class="ov-title">what is in the system</div>
        <div class="ov-kpi-grid q-mb-lg">
            <div class="ov-kpi">
                <div class="ov-kpi-head"><q-icon name="bi-clock-history" size="13px" />last backup</div>
                <div class="ov-kpi-value mt-small">{{ status && status.lastBackup ? ago(status.lastBackup.at) : 'never' }}</div>
                <div class="ov-kpi-sub">{{ status && status.lastBackup ? when(status.lastBackup.at) : 'make the first one below' }}</div>
            </div>
            <div class="ov-kpi">
                <div class="ov-kpi-head"><q-icon name="bi-images" size="13px" />photos and files</div>
                <div class="ov-kpi-value">{{ status ? number(status.files.photos + status.files.avatars) : '-' }}</div>
                <div class="ov-kpi-sub">{{ status ? size(status.files.photoBytes + status.files.avatarBytes) : '' }}</div>
            </div>
            <div class="ov-kpi">
                <div class="ov-kpi-head"><q-icon name="bi-database" size="13px" />records</div>
                <div class="ov-kpi-value">{{ status ? '~' + number(status.database.approxRows) : '-' }}</div>
                <div class="ov-kpi-sub">in {{ status ? status.database.tables : '-' }} tables</div>
            </div>
            <div class="ov-kpi">
                <div class="ov-kpi-head"><q-icon name="bi-envelope" size="13px" />emails waiting</div>
                <div class="ov-kpi-value">{{ status ? number(status.mail.waiting) : '-' }}</div>
                <div class="ov-kpi-sub">{{ status && status.mail.failed ? status.mail.failed + ' could not be sent' : 'sent in the background' }}</div>
            </div>
        </div>

        <div class="ov-duo q-mb-lg">
            <!-- ---------------------------------------------------------------- backup -->
            <div class="ov-card">
                <div class="ov-card-head">
                    <div class="ov-card-title">Download a backup</div>
                    <div class="ov-card-note">super admin and admin</div>
                </div>
                <p class="mt-text">
                    One zip file with <b>every record</b> in the system (feedback, accounts, discussions, surveys, settings, history)
                    and <b>every photo and document</b> that was uploaded. It is made while people keep working.
                </p>
                <p class="mt-text mt-warn">
                    <q-icon name="bi-shield-lock" size="14px" /> The file holds personal data of citizens and staff. Keep it on an
                    encrypted drive or in a place only administrators can reach. Never email it or share it.
                </p>
                <q-btn
                    unelevated no-caps color="primary" icon="bi-download" label="Download backup" class="radius-xl"
                    :loading="downloading" :disable="restoring" @click="download"
                />
                <div v-if="downloading" class="mt-hint q-mt-sm">
                    Making the backup. The download starts as soon as it is ready: the browser shows its progress. Do not close this page.
                </div>
                <div class="ov-card-foot">
                    You will be reminded here and in the notification bell every morning that a day has passed without a backup.
                </div>
            </div>

            <!-- ---------------------------------------------------------------- restore -->
            <div class="ov-card" v-if="status && status.canRestore">
                <div class="ov-card-head">
                    <div class="ov-card-title">Restore from a backup</div>
                    <div class="ov-card-note">super admin only</div>
                </div>

                <!-- 1: choose the file -->
                <template v-if="phase === 'idle'">
                    <p class="mt-text">
                        Puts a backup file back. <b>This replaces all the records in the system</b> with the ones in the file: anything
                        entered after the backup was made is gone. A copy of the data as it is now is saved on the server first.
                    </p>
                    <q-file
                        v-model="file" outlined dense accept=".zip" label="Choose the backup (.zip)" :disable="restoring"
                        @update:model-value="upload"
                    >
                        <template #prepend><q-icon name="bi-file-earmark-zip" size="18px" /></template>
                    </q-file>
                </template>

                <!-- 2: uploading -->
                <template v-else-if="phase === 'uploading'">
                    <div class="mt-text">Sending and checking {{ file && file.name }}</div>
                    <q-linear-progress :value="uploadPct" rounded size="10px" color="primary" class="q-mt-sm" />
                    <div class="mt-hint q-mt-xs">{{ Math.round(uploadPct * 100) }}%</div>
                </template>

                <!-- 3: what is in it, and the confirmation -->
                <template v-else-if="phase === 'ready'">
                    <div class="mt-found">
                        <div class="mt-found-row"><span>Made on</span><b>{{ when(found.createdAt) }}</b></div>
                        <div class="mt-found-row"><span>Records</span><b>{{ number(found.rows) }} in {{ found.tables }} tables</b></div>
                        <div class="mt-found-row"><span>Photos and files</span><b>{{ found.includesFiles ? number(found.photos + found.avatars) + ' (' + size(found.fileBytes) + ')' : 'none in this backup' }}</b></div>
                    </div>
                    <div v-for="w in warnings" :key="w" class="mt-hint mt-warn q-mt-sm"><q-icon name="bi-info-circle" size="13px" /> {{ w }}</div>
                    <p class="mt-text q-mt-md">
                        Everyone is held out while it runs (it takes about a minute) and has to sign in again afterwards. Type
                        <b>RESTORE</b> to confirm.
                    </p>
                    <q-input v-model="confirmText" outlined dense placeholder="RESTORE" autocomplete="off" @keyup.enter="startRestore" />
                    <div class="row q-gutter-sm q-mt-sm">
                        <q-btn unelevated no-caps color="negative" label="Restore now" class="radius-xl" :disable="confirmText.trim() !== 'RESTORE'" @click="startRestore" />
                        <q-btn flat no-caps label="Cancel" class="radius-xl" @click="discard" />
                    </div>
                </template>

                <!-- 4: running / finished -->
                <template v-else>
                    <div class="mt-text"><b>{{ progress.message }}</b></div>
                    <q-linear-progress
                        :value="progress.phase === 'done' ? 1 : restoreFraction" rounded size="10px"
                        :color="progress.phase === 'failed' ? 'negative' : progress.phase === 'done' ? 'positive' : 'primary'"
                        class="q-mt-sm"
                    />
                    <div class="mt-hint q-mt-xs" v-if="progress.running">
                        {{ number(progress.rowsDone) }} of {{ number(progress.rowsTotal) }} records
                        <span v-if="progress.filesTotal">&middot; {{ number(progress.filesDone) }} of {{ number(progress.filesTotal) }} files</span>
                    </div>
                    <div class="mt-hint mt-warn q-mt-xs" v-if="progress.error">{{ progress.error }}</div>
                    <div class="mt-hint q-mt-xs" v-if="progress.safetyCopy">The data as it was before is kept on the server as {{ progress.safetyCopy }}.</div>
                    <div class="row q-gutter-sm q-mt-md" v-if="!progress.running">
                        <q-btn v-if="progress.phase === 'done'" unelevated no-caps color="primary" label="Sign in again" class="radius-xl" @click="signInAgain" />
                        <q-btn v-else flat no-caps label="Close" class="radius-xl" @click="reset" />
                    </div>
                </template>
            </div>
        </div>

        <!-- ---------------------------------------------------------------- history -->
        <div class="ov-title">history</div>
        <div class="ov-card">
            <div v-if="!history.length" class="mt-hint">Nothing yet.</div>
            <div v-for="h in history" :key="h.id" class="mt-hist">
                <q-icon :name="h.kind === 'restore' ? 'bi-arrow-counterclockwise' : 'bi-download'" size="16px" :color="h.status === 'ok' ? 'primary' : 'negative'" />
                <div class="mt-hist-main">
                    <div class="mt-hist-title">
                        {{ h.kind === 'restore' ? 'Restore' : 'Backup' }}
                        <span v-if="h.status !== 'ok'" class="mt-bad">{{ h.status === 'running' ? 'did not finish' : 'failed' }}</span>
                    </div>
                    <div class="mt-hint">
                        {{ when(h.at) }}<span v-if="h.by"> &middot; {{ h.by }}</span>
                        <span v-if="h.status === 'ok' && h.rows !== null"> &middot; {{ number(h.rows) }} records</span>
                        <span v-if="h.status === 'ok' && h.files"> &middot; {{ number(h.files) }} files</span>
                        <span v-if="h.status === 'ok' && h.sizeBytes"> &middot; {{ size(h.sizeBytes) }}</span>
                    </div>
                </div>
            </div>
        </div>
    </div>
</template>

<script setup>
import { ref, computed, onMounted, onBeforeUnmount } from 'vue';
import { useQuasar } from 'quasar';
import { useRouter } from 'vue-router';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';

const $q = useQuasar();
const router = useRouter();
const authStore = useAuthStore();

const status = ref(null);
const history = ref([]);
const downloading = ref(false);

// restore: idle -> uploading -> ready -> running
const phase = ref('idle');
const file = ref(null);
const uploadPct = ref(0);
const uploadId = ref(null);
const found = ref(null);
const warnings = ref([]);
const confirmText = ref('');
const progress = ref({});
let poll = null;

const restoring = computed(() => phase.value === 'running' || (status.value && status.value.restore && status.value.restore.running));
const restoreFraction = computed(() => {
    const p = progress.value;
    if (p.phase === 'files' && p.filesTotal) return 0.5 + 0.5 * (p.filesDone / p.filesTotal);
    if (p.phase === 'database' && p.rowsTotal) return 0.5 * (p.rowsDone / p.rowsTotal);
    return 0.02;
});

// ---------------------------------------------------------------- showing numbers
const number = (n) => Number(n || 0).toLocaleString();
const size = (b) => {
    const n = Number(b || 0);
    if (n >= 1024 ** 3) return (n / 1024 ** 3).toFixed(1) + ' GB';
    if (n >= 1024 ** 2) return (n / 1024 ** 2).toFixed(1) + ' MB';
    return Math.max(1, Math.round(n / 1024)) + ' KB';
};
const when = (d) => (d ? new Date(d).toLocaleString([], { year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '');
const ago = (d) => {
    const s = (Date.now() - new Date(d).getTime()) / 1000;
    if (s < 90) return 'just now';
    if (s < 5400) return Math.round(s / 60) + ' minutes ago';
    if (s < 129600) return Math.round(s / 3600) + ' hours ago';
    return Math.round(s / 86400) + ' days ago';
};
const fail = (error, fallback) => $q.notify({ type: 'negative', message: error?.response?.data?.message || fallback });

// ---------------------------------------------------------------- loading
const load = async () => {
    try {
        const [s, h] = await Promise.all([api.get('/maintenance/status'), api.get('/maintenance/history')]);
        status.value = s.data;
        history.value = h.data.items;
        // opened while a restore is running (or by someone else): follow it
        if (s.data.restore && s.data.restore.running && phase.value !== 'running') follow();
    } catch (error) {
        fail(error, 'The status could not be loaded.');
    }
};

// ---------------------------------------------------------------- backup
const download = async () => {
    downloading.value = true;
    try {
        const { data } = await api.post('/maintenance/backup/ticket');
        // the browser downloads it by itself: straight to disk, however big it is
        window.location.href = `${process.env.VUE_APP_BACKEND_URL}${data.url}`;
        // the page cannot know when the download ends: look again in a while
        setTimeout(() => { downloading.value = false; load(); }, 15000);
        setTimeout(load, 60000);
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
        uploadId.value = data.uploadId;
        found.value = data.summary;
        warnings.value = data.warnings || [];
        confirmText.value = '';
        phase.value = 'ready';
    } catch (error) {
        fail(error, 'The file could not be sent.');
        reset();
    }
};

const discard = async () => {
    if (uploadId.value) await api.delete(`/maintenance/restore/upload/${uploadId.value}`).catch(() => {});
    reset();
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
            const status = error?.response?.status;
            if (status === 401 || status === 403) { clearInterval(poll); progress.value = { running: false, phase: 'done', message: 'The backup is restored. Your session has ended: sign in again.' }; return; }
            if (++misses > 20) { clearInterval(poll); progress.value = { running: false, phase: 'failed', message: 'Lost contact with the server.', error: 'Reload the page to see how far it got.' }; }
        }
    }, 1500);
};

const reset = () => {
    clearInterval(poll);
    phase.value = 'idle';
    file.value = null;
    uploadId.value = null;
    found.value = null;
    warnings.value = [];
    confirmText.value = '';
    load();
};

const signInAgain = async () => {
    await authStore.logout();
    router.push('/');
};

// something changed on the server (a backup was made, mail went out): look again
useLiveRefresh(['maintenance'], load);
onMounted(load);
onBeforeUnmount(() => clearInterval(poll));
</script>

<style scoped>
.mt-page { max-width: 1100px; }
.mt-banner { background: #FFF8E0; color: #6B4E00; border: 1px solid #F5DD8A; }
.mt-text { font-size: 13px; line-height: 1.55; color: #16233A; margin: 0 0 12px; }
.mt-hint { font-size: 12px; color: #8493AC; }
.mt-warn { color: #9A6B00; }
.mt-bad { color: #C10015; font-weight: 600; font-size: 12px; margin-left: 6px; }
.mt-small { font-size: 20px; margin-top: 10px; }
.mt-found { border: 1px solid #E3EAF4; border-radius: 10px; padding: 8px 12px; background: #F8FAFD; }
.mt-found-row { display: flex; justify-content: space-between; gap: 12px; font-size: 13px; padding: 4px 0; color: #16233A; }
.mt-found-row span { color: #8493AC; }
.mt-hist { display: flex; align-items: center; gap: 12px; padding: 9px 0; border-bottom: 1px solid #EEF2F8; }
.mt-hist:last-child { border-bottom: 0; }
.mt-hist-title { font-size: 13px; font-weight: 600; color: #16233A; }
</style>
