<template>
    <AuthShell
        :title="t('register.title')"
        :subtitle="t('register.subtitle')"
        auth
        icon="bi-person-plus"
        :headline="t('register.headline')"
        :lead="t('register.lead')"
        :steps="SIDE_STEPS"
    >
        <form class="lgn-stack" @submit.prevent="SubmitRegister()">
            <div class="lgn-sec"><span>{{ t('register.secName') }}</span></div>
            <div class="lgn-grid">
                <div>
                    <q-input v-model="registerForm.firstname" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.firstName')" :error="!!RegisterErrors.firstname" autocomplete="given-name" autofocus />
                    <div class="lgn-err" v-if="RegisterErrors.firstname">{{ RegisterErrors.firstname }}</div>
                </div>
                <div>
                    <q-input v-model="registerForm.lastname" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.lastName')" :error="!!RegisterErrors.lastname" autocomplete="family-name" />
                    <div class="lgn-err" v-if="RegisterErrors.lastname">{{ RegisterErrors.lastname }}</div>
                </div>
            </div>

            <div class="lgn-sec"><span>{{ t('register.secContact') }}</span></div>
            <div>
                <q-input v-model="registerForm.email" type="email" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.email')" :error="!!RegisterErrors.email" autocomplete="email">
                    <template #prepend><q-icon name="bi-envelope" size="18px" /></template>
                </q-input>
                <div class="lgn-err" v-if="RegisterErrors.email">{{ RegisterErrors.email }}</div>
            </div>
            <div>
                <q-input v-model="registerForm.phoneNo" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.phone')" :error="!!RegisterErrors.phoneNo" autocomplete="tel">
                    <template #prepend><q-icon name="bi-telephone" size="18px" /></template>
                </q-input>
                <div class="lgn-err" v-if="RegisterErrors.phoneNo">{{ RegisterErrors.phoneNo }}</div>
            </div>

            <div class="lgn-sec"><span>{{ t('register.secPassword') }}</span></div>
            <div class="lgn-grid">
                <div>
                    <q-input v-model="registerForm.password" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.password')" :error="!!RegisterErrors.password" autocomplete="new-password">
                        <template #append><q-icon :name="showPassword ? 'bi-eye' : 'bi-eye-slash'" size="18px" class="cursor-pointer" @click="showPassword = !showPassword" /></template>
                    </q-input>
                    <div class="lgn-err" v-if="RegisterErrors.password">{{ RegisterErrors.password }}</div>
                </div>
                <div>
                    <q-input v-model="registerForm.confirmPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.confirmPassword')" :error="!!RegisterErrors.confirmPassword" autocomplete="new-password" />
                    <div class="lgn-err" v-if="RegisterErrors.confirmPassword">{{ RegisterErrors.confirmPassword }}</div>
                </div>
            </div>
            <div class="lgn-hint">{{ t('register.hint') }}</div>

            <q-btn type="submit" unelevated rounded no-caps color="primary" :label="t('register.submit')" class="lgn-btn full-width" :loading="RegisterLoading" />
        </form>

        <GoogleSignIn text="signup_with" />

        <div class="lgn-help">
            {{ t('register.haveAccount') }}
            <router-link class="lgn-link lgn-link--b" to="/login">{{ t('register.signIn') }}</router-link>
        </div>

        <div class="lgn-note">
            <q-icon name="bi-shield-check" size="18px" />
            <div>{{ t('register.privacy') }}</div>
        </div>
    </AuthShell>
</template>

<script setup>
import { ref, reactive, computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { serverMessage } from 'src/i18n';
import { useRouter } from 'vue-router';
import { useQuasar } from 'quasar';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';
import GoogleSignIn from 'src/components/GoogleSignIn.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`register.step${n}Title`), text: t(`register.step${n}Text`) })));
const $q = useQuasar();
const router = useRouter();
const authStore = useAuthStore();

const RegisterLoading = ref(false);
const showPassword = ref(false);
const registerForm = reactive({
    firstname: '', lastname: '', email: '', phoneNo: '', password: '', confirmPassword: ''
});
const RegisterErrors = reactive({
    firstname: '', lastname: '', email: '', phoneNo: '', password: '', confirmPassword: ''
});

const validateRegister = () => {
    let isError = false;
    Object.keys(RegisterErrors).forEach(k => { RegisterErrors[k] = ''; });

    if (!registerForm.firstname) { RegisterErrors.firstname = t('register.firstNameRequired'); isError = true; }
    if (!registerForm.lastname) { RegisterErrors.lastname = t('register.lastNameRequired'); isError = true; }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!registerForm.email) { RegisterErrors.email = t('register.emailRequired'); isError = true; }
    else if (!emailRegex.test(registerForm.email)) { RegisterErrors.email = t('register.emailInvalid'); isError = true; }

    const phoneRegex = /^(09|\+639)\d{9}$/;
    if (!registerForm.phoneNo) { RegisterErrors.phoneNo = t('register.phoneRequired'); isError = true; }
    else if (!phoneRegex.test(registerForm.phoneNo)) { RegisterErrors.phoneNo = t('register.phoneInvalid'); isError = true; }

    if (!registerForm.password) { RegisterErrors.password = t('register.passwordRequired'); isError = true; }
    else if (registerForm.password.length < 8) { RegisterErrors.password = t('register.passwordMin'); isError = true; }

    if (registerForm.confirmPassword !== registerForm.password) { RegisterErrors.confirmPassword = t('register.passwordMismatch'); isError = true; }

    return !isError;
};

const SubmitRegister = async () => {
    if (!validateRegister()) return;
    RegisterLoading.value = true;
    try {
        const sent = await authStore.register({
            firstname: registerForm.firstname,
            lastname: registerForm.lastname,
            email: registerForm.email,
            phoneNo: registerForm.phoneNo,
            password: registerForm.password,
        });
        const byText = sent.channel === 'sms';
        $q.notify({ type: 'positive', message: t(byText ? 'register.createdSms' : 'register.created') });
        router.push({ path: '/verify-email', query: { email: registerForm.email, channel: sent.channel, to: byText ? sent.sentTo : undefined } });
    } catch (e) {
        const apiError = e.response?.data?.errors?.[0];
        $q.notify({ type: 'negative', message: serverMessage(apiError?.msg || e.response?.data?.message, 'register.failed') });
    } finally {
        RegisterLoading.value = false;
    }
};
</script>
