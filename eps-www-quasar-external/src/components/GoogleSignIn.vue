<template>
    <div v-if="enabled" class="gsi">
        <div class="gsi-or"><span>{{ t('google.or') }}</span></div>
        <div class="gsi-btn" ref="host" :class="{ 'gsi-btn--busy': busy }"></div>
        <div class="gsi-busy" v-if="busy"><q-spinner size="18px" color="primary" /> {{ t('google.checking') }}</div>
        <div class="lgn-alert lgn-alert--bad" v-if="error"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ error }}</div></div>
    </div>
</template>

<script setup>
import { ref, onMounted, onBeforeUnmount, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAuthStore } from 'src/stores/auth-store';
import { serverMessage } from 'src/i18n';
import { googleClientId, loadGoogleIdentity } from 'src/composables/useGoogleIdentity';

// text: 'signin_with' | 'signup_with' | 'continue_with' (the wording Google puts on its button)
const props = defineProps({ text: { type: String, default: 'continue_with' } });

const { t, locale } = useI18n();
const router = useRouter();
const auth = useAuthStore();

const enabled = !!googleClientId;
const host = ref(null);
const busy = ref(false);
const error = ref('');
let alive = true;

const onCredential = async (response) => {
    error.value = '';
    busy.value = true;
    try {
        const result = await auth.googleSignIn(response.credential);
        router.push(result.needsProfile ? '/complete-profile' : '/home');
    } catch (e) {
        error.value = e.response ? serverMessage(e.response.data?.message, 'google.failed') : t('google.offline');
    } finally {
        busy.value = false;
    }
};

const draw = async () => {
    if (!enabled || !host.value) return;
    try {
        const id = await loadGoogleIdentity(locale.value);
        if (!alive || !host.value) return;
        id.initialize({ client_id: googleClientId, callback: onCredential, ux_mode: 'popup', auto_select: false, cancel_on_tap_outside: true });
        host.value.innerHTML = '';
        id.renderButton(host.value, {
            type: 'standard', theme: 'outline', size: 'large', shape: 'pill', logo_alignment: 'left',
            text: props.text, locale: locale.value === 'fil' ? 'fil' : 'en',
            width: Math.max(200, Math.min(400, host.value.parentElement?.clientWidth || 360)),
        });
    } catch (e) {
        if (alive) error.value = t('google.unavailable');
    }
};

onMounted(draw);
watch(locale, draw);
onBeforeUnmount(() => { alive = false; });
</script>

<style scoped>
.gsi { margin-top: 16px; display: flex; flex-direction: column; gap: 12px; align-items: stretch; }
.gsi-or { display: flex; align-items: center; gap: 12px; color: #8493AC; font-size: 12px; }
.gsi-or::before, .gsi-or::after { content: ''; flex: 1; height: 1px; background: #E4EAF3; }
.gsi-btn { display: flex; justify-content: center; min-height: 44px; }
.gsi-btn--busy { opacity: .5; pointer-events: none; }
.gsi-busy { display: flex; align-items: center; justify-content: center; gap: 8px; font-size: 12.5px; color: #4C5C79; }
</style>
