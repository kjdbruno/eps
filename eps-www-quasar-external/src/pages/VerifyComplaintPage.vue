<template>
    <AuthShell
        :title="t('verifyComplaint.title')"
        :subtitle="t('verifyComplaint.subtitle')"
        auth
        icon="bi-patch-check"
        :headline="t('verifyComplaint.headline')"
        :lead="t('verifyComplaint.lead')"
        :steps="SIDE_STEPS"
    >
        <div v-if="!referenceNo" class="lgn-stack">
            <!-- The verification code is the only thing needed — it is unique per complaint, so there is no
                 reference number to type here. Enter the 6 digits from the email; the reference number
                 comes back once it is confirmed. -->
            <div class="lgn-otp">
            <q-input
                v-for="(digit, index) in complaintOtp.code.value"
                :key="index"
                :ref="el => { if (el) complaintOtp.inputs.value[index] = el }"
                outlined
                maxlength="1"
                v-model="complaintOtp.code.value[index]"
                input-class="otp-input"
                class="otp-box"
                @update:model-value="val => complaintOtp.onInput(val, index)"
                @keydown.backspace="complaintOtp.onBackspace(index)"
                @paste="complaintOtp.onPaste"
            />
        </div>
            <div class="lgn-alert lgn-alert--bad" v-if="VerifyError"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ VerifyError }}</div></div>
            <q-btn unelevated rounded no-caps color="primary" :label="t('verifyComplaint.verify')" class="lgn-btn full-width" :loading="VerifyLoading" @click="SubmitComplaintOTP()" />
        </div>

        <!-- Verified — hand over the reference number to link it to an account with. -->
        <div v-else class="lgn-done">
            <span class="lgn-done-ico"><q-icon name="bi-check-lg" /></span>
            <div class="lgn-done-t">{{ t('verifyComplaint.verified') }}</div>
            <div class="lgn-done-l">{{ t('verifyComplaint.refNo') }}</div>
            <div class="lgn-done-ref">{{ referenceNo }}</div>
            <div class="lgn-done-s">{{ t('verifyComplaint.saveThis') }}</div>
            <q-btn unelevated rounded no-caps color="primary" :label="t('verifyComplaint.signInClaim')" to="/login" class="lgn-btn full-width" />
        </div>

        <div class="lgn-note">
            <q-icon name="bi-envelope" size="18px" />
            <i18n-t keypath="verifyComplaint.note" tag="div">
                <template #link><router-link to="/file-complaint" class="text-primary">{{ t('verifyComplaint.fileAgain') }}</router-link></template>
            </i18n-t>
        </div>
    </AuthShell>
</template>

<script setup>
import { ref, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { serverMessage } from 'src/i18n';
import { api } from 'src/boot/axios';
import { useOtpInput } from 'src/composables/useOtpInput';
import AuthShell from 'src/components/AuthShell.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3, 4].map(n => ({ title: t(`verifyComplaint.step${n}Title`), text: t(`verifyComplaint.step${n}Text`) })));
const VerifyLoading = ref(false);
const VerifyError = ref('');
const referenceNo = ref('');
const complaintOtp = useOtpInput();

const SubmitComplaintOTP = async () => {
    VerifyError.value = '';
    if (!complaintOtp.isComplete()) {
        VerifyError.value = t('otp.fullCode');
        return;
    }
    VerifyLoading.value = true;
    try {
        const response = await api.post('/complaint/otp/validate', { otp: complaintOtp.value() });
        referenceNo.value = response.data.complaint.referenceNo;
    } catch (e) {
        VerifyError.value = serverMessage(e.response?.data?.message, 'verifyComplaint.invalidCode');
    } finally {
        VerifyLoading.value = false;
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
