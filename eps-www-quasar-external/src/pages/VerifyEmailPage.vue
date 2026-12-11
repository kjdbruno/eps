<template>
    <AuthShell
        :title="t('verifyEmail.title')"
        :subtitle="t('verifyEmail.subtitle', { email: email || t('verifyEmail.yourEmail') })"
        auth
        icon="bi-envelope-check"
        :headline="t('verifyEmail.headline')"
        :lead="t('verifyEmail.lead')"
        :steps="SIDE_STEPS"
    >
        <div class="lgn-stack">
            <div class="lgn-otp">
            <q-input rounded dense
                v-for="(digit, index) in emailOtp.code.value"
                :key="index"
                :ref="el => { if (el) emailOtp.inputs.value[index] = el }"
                outlined
                maxlength="1"
                v-model="emailOtp.code.value[index]"
                input-class="otp-input"
                class="otp-box"
                @update:model-value="val => emailOtp.onInput(val, index)"
                @keydown.backspace="emailOtp.onBackspace(index)"
                @paste="emailOtp.onPaste"
            />
        </div>
            <div class="lgn-alert lgn-alert--bad" v-if="VerifyEmailError"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ VerifyEmailError }}</div></div>

            <q-btn unelevated rounded no-caps color="primary" :label="t('verifyEmail.verify')" class="lgn-btn full-width" :loading="VerifyEmailLoading" @click="SubmitVerifyEmail()" />
            <q-btn flat rounded no-caps color="primary" :label="t('verifyEmail.resend')" class="full-width" @click="ResendVerification()" />
        </div>

        <div class="lgn-note">
            <q-icon name="bi-envelope" size="18px" />
            <div>{{ t('verifyEmail.note') }}</div>
        </div>
    </AuthShell>
</template>

<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { serverMessage } from 'src/i18n';
import { useRouter, useRoute } from 'vue-router';
import { useQuasar } from 'quasar';
import { useAuthStore } from 'src/stores/auth-store';
import { useOtpInput } from 'src/composables/useOtpInput';
import AuthShell from 'src/components/AuthShell.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`verifyEmail.step${n}Title`), text: t(`verifyEmail.step${n}Text`) })));
const $q = useQuasar();
const router = useRouter();
const route = useRoute();
const authStore = useAuthStore();

const email = ref(route.query.email || '');
const VerifyEmailLoading = ref(false);
const VerifyEmailError = ref('');
const emailOtp = useOtpInput();

const SubmitVerifyEmail = async () => {
    VerifyEmailError.value = '';
    if (!email.value) {
        VerifyEmailError.value = t('verifyEmail.missingEmail');
        return;
    }
    if (!emailOtp.isComplete()) {
        VerifyEmailError.value = t('otp.fullCode');
        return;
    }
    VerifyEmailLoading.value = true;
    try {
        await authStore.verifyEmail(email.value, emailOtp.value());
        router.push('/home');
    } catch (e) {
        VerifyEmailError.value = serverMessage(e.response?.data?.message, 'verifyEmail.invalidCode');
    } finally {
        VerifyEmailLoading.value = false;
    }
};

const ResendVerification = async () => {
    if (!email.value) {
        VerifyEmailError.value = t('verifyEmail.missingEmail');
        return;
    }
    try {
        await authStore.resendVerification(email.value);
        $q.notify({ type: 'positive', message: t('verifyEmail.resent') });
    } catch (e) {
        $q.notify({ type: 'negative', message: serverMessage(e.response?.data?.message, 'verifyEmail.resendFailed') });
    }
};
</script>

<style lang="css">
.otp-input {
    text-align: center;
    font-size: 22px;
    font-weight: 700;
}
</style>

<style scoped>
.otp-box {
    width: clamp(38px, 12vw, 56px);
}
</style>
