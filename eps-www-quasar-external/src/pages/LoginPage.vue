<template>
    <AuthShell
        :title="t('login.title')"
        :subtitle="t('login.subtitle')"
        auth
        icon="bi-person-circle"
        :headline="t('login.headline')"
        :lead="t('login.lead')"
        :steps="SIDE_STEPS"
    >
        <form class="lgn-stack" @submit.prevent="SubmitLogin()">
            <div class="lgn-alert lgn-alert--bad" v-if="LoginError"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ LoginError }}</div></div>

            <q-input v-model="loginEmail" type="email" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('login.email')" :error="!!LoginError" autocomplete="email" autofocus>
                <template #prepend><q-icon name="bi-envelope" size="18px" /></template>
            </q-input>
            <q-input v-model="loginPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('login.password')" :error="!!LoginError" autocomplete="current-password">
                <template #prepend><q-icon name="bi-lock" size="18px" /></template>
                <template #append><q-icon :name="showPassword ? 'bi-eye' : 'bi-eye-slash'" size="18px" class="cursor-pointer" @click="showPassword = !showPassword" /></template>
            </q-input>
            <div class="lgn-row-end">
                <router-link class="lgn-link" to="/forgot-password">{{ t('login.forgot') }}</router-link>
            </div>

            <q-btn type="submit" unelevated rounded no-caps color="primary" :label="t('login.submit')" class="lgn-btn full-width" :loading="LoginLoading" />
        </form>

        <GoogleSignIn text="signin_with" />

        <div class="lgn-help">
            {{ t('login.newHere') }}
            <router-link class="lgn-link lgn-link--b" to="/register">{{ t('login.create') }}</router-link>
        </div>

        <div class="lgn-note">
            <q-icon name="bi-person-plus" size="18px" />
            <div>{{ t('login.note') }}</div>
        </div>
    </AuthShell>
</template>

<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { serverMessage } from 'src/i18n';
import { useRouter } from 'vue-router';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';
import GoogleSignIn from 'src/components/GoogleSignIn.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`login.step${n}Title`), text: t(`login.step${n}Text`) })));

const router = useRouter();
const authStore = useAuthStore();

const LoginLoading = ref(false);
const LoginError = ref('');
const loginEmail = ref('');
const loginPassword = ref('');
const showPassword = ref(false);

const SubmitLogin = async () => {
    LoginError.value = '';
    LoginLoading.value = true;
    try {
        await authStore.loginCitizen(loginEmail.value, loginPassword.value);
        router.push('/home');
    } catch (e) {
        if (e.response?.data?.notVerified) {
            router.push({ path: '/verify-email', query: { email: e.response.data.email || loginEmail.value } });
        } else {
            LoginError.value = serverMessage(e.response?.data?.errors?.[0]?.msg || e.response?.data?.message, 'server.invalidLogin');
        }
    } finally {
        LoginLoading.value = false;
    }
};
</script>
