<template>
    <AuthShell
        :title="t('verifyEmail.title')"
        :subtitle="subtitle"
        auth
        icon="bi-shield-check"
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
            <q-btn flat rounded no-caps color="primary" icon="bi-arrow-clockwise" :label="t('verifyEmail.resend')" class="pt-act full-width" @click="ResendVerification()" />
            <q-btn v-if="channel !== 'email'" flat rounded no-caps color="primary" icon="bi-envelope" :label="t('verifyEmail.byEmail')" class="pt-act full-width" @click="ResendVerification('email')" />
        </div>

        <div class="lgn-note">
            <q-icon name="bi-chat-dots" size="18px" />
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
// where the code went: 'sms', 'email', or '' when this page was reached from the sign-in (either one)
const channel = ref(route.query.channel || '');
const sentTo = ref(route.query.to || '');
const subtitle = computed(() => {
    if (channel.value === 'sms') return t('verifyEmail.subtitleSms', { phone: sentTo.value });
    const to = email.value || t('verifyEmail.yourEmail');
    return t(channel.value === 'email' ? 'verifyEmail.subtitle' : 'verifyEmail.subtitleEither', { email: to });
});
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

const ResendVerification = async (by) => {
    if (!email.value) {
        VerifyEmailError.value = t('verifyEmail.missingEmail');
        return;
    }
    try {
        const sent = await authStore.resendVerification(email.value, by);
        channel.value = sent.channel;
        sentTo.value = sent.sentTo;
        $q.notify({ type: 'positive', message: t(sent.channel === 'sms' ? 'verifyEmail.resentSms' : 'verifyEmail.resent') });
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
