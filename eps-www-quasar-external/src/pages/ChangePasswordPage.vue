<template>
    <AuthShell
        :title="t('changePassword.title')"
        :subtitle="t('changePassword.subtitle')"
        auth
        icon="bi-key"
        :headline="t('changePassword.headline')"
        :lead="t('changePassword.lead')"
        :steps="SIDE_STEPS"
    >
        <form class="lgn-stack" @submit.prevent="Submit()">
            <div class="lgn-alert lgn-alert--bad" v-if="FormError"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ FormError }}</div></div>

            <q-input v-model="currentPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('changePassword.current')" autocomplete="current-password" autofocus>
                <template #prepend><q-icon name="bi-lock" size="18px" /></template>
                <template #append><q-icon :name="showPassword ? 'bi-eye' : 'bi-eye-slash'" size="18px" class="cursor-pointer" @click="showPassword = !showPassword" /></template>
            </q-input>
            <q-input v-model="newPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('changePassword.newPassword')" autocomplete="new-password">
                <template #prepend><q-icon name="bi-lock-fill" size="18px" /></template>
            </q-input>
            <q-input v-model="confirmPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('changePassword.confirmNew')" autocomplete="new-password">
                <template #prepend><q-icon name="bi-lock-fill" size="18px" /></template>
            </q-input>
            <div class="lgn-hint">{{ t('changePassword.hint') }}</div>
            <q-btn type="submit" unelevated rounded no-caps color="primary" :label="t('changePassword.save')" class="lgn-btn full-width" :loading="Loading" />
        </form>

        <div class="lgn-help">
            {{ t('changePassword.notNow') }}
            <a class="lgn-link lgn-link--b cursor-pointer" @click="LogOut()">{{ t('changePassword.logOut') }}</a>
        </div>
    </AuthShell>
</template>

<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { serverMessage } from 'src/i18n';
import { useRouter } from 'vue-router';
import { useQuasar } from 'quasar';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';

// Where an account that still has the temporary password it was emailed ends up after its first login (see
// User.mustChangePassword in the API: it refuses everything else until the password is changed).
const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`changePassword.step${n}Title`), text: t(`changePassword.step${n}Text`) })));

const $q = useQuasar();
const router = useRouter();
const authStore = useAuthStore();

const showPassword = ref(false);
const currentPassword = ref('');
const newPassword = ref('');
const confirmPassword = ref('');
const Loading = ref(false);
const FormError = ref('');

const Submit = async () => {
    FormError.value = '';
    if (!currentPassword.value) { FormError.value = t('changePassword.enterTemp'); return; }
    if (newPassword.value.length < 8) { FormError.value = t('changePassword.min'); return; }
    if (newPassword.value === currentPassword.value) { FormError.value = t('changePassword.same'); return; }
    if (newPassword.value !== confirmPassword.value) { FormError.value = t('changePassword.mismatch'); return; }

    Loading.value = true;
    try {
        await api.post('/change-password', { currentPassword: currentPassword.value, newPassword: newPassword.value });
        authStore.user = { ...authStore.user, mustChangePassword: false };
        localStorage.setItem('user', JSON.stringify(authStore.user));
        $q.notify({ type: 'positive', message: t('changePassword.changed') });
        router.push('/home');
    } catch (e) {
        FormError.value = serverMessage(e.response?.data?.message, 'changePassword.failed');
    } finally {
        Loading.value = false;
    }
};

const LogOut = async () => {
    try { await api.post('/logout'); } catch (e) { /* the session is cleared here either way */ }
    authStore.clearAuthData();
    router.push('/login');
};
</script>
