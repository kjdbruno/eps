<template>
    <AuthShell
        :title="t('completeProfile.title')"
        :subtitle="t('completeProfile.subtitle')"
        auth
        icon="bi-person-check"
        :headline="t('completeProfile.headline')"
        :lead="t('completeProfile.lead')"
        :steps="[]"
    >
        <form class="lgn-stack" @submit.prevent="submit()">
            <div class="lgn-alert lgn-alert--bad" v-if="formError"><q-icon name="bi-exclamation-circle" size="18px" /><div>{{ formError }}</div></div>

            <q-input :model-value="profile.email" readonly outlined rounded dense hide-bottom-space>
                <template #prepend><q-icon name="bi-envelope" size="18px" /></template>
                <template #append><q-icon name="bi-patch-check-fill" size="18px" color="positive"><q-tooltip>{{ t('completeProfile.verified') }}</q-tooltip></q-icon></template>
            </q-input>
            <div class="lgn-grid">
                <div>
                    <q-input v-model="form.firstname" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.firstName')" :error="!!errors.firstname" autocomplete="given-name" />
                    <div class="lgn-err" v-if="errors.firstname">{{ errors.firstname }}</div>
                </div>
                <div>
                    <q-input v-model="form.lastname" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.lastName')" :error="!!errors.lastname" autocomplete="family-name" />
                    <div class="lgn-err" v-if="errors.lastname">{{ errors.lastname }}</div>
                </div>
            </div>
            <div>
                <q-input v-model="form.phoneNo" outlined rounded dense hide-bottom-space no-error-icon :placeholder="t('register.phone')" :error="!!errors.phoneNo" autocomplete="tel" autofocus>
                    <template #prepend><q-icon name="bi-telephone" size="18px" /></template>
                </q-input>
                <div class="lgn-err" v-if="errors.phoneNo">{{ errors.phoneNo }}</div>
            </div>
            <div class="lgn-hint">{{ t('completeProfile.whyPhone') }}</div>

            <q-btn type="submit" unelevated rounded no-caps color="primary" :label="t('completeProfile.submit')" class="lgn-btn full-width" :loading="loading" />
        </form>

        <div class="lgn-help">
            <a class="lgn-link lgn-link--b" href="#" @click.prevent="other()">{{ t('completeProfile.other') }}</a>
        </div>
    </AuthShell>
</template>

<script setup>
import { reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { serverMessage } from 'src/i18n';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';

const { t } = useI18n();
const router = useRouter();
const auth = useAuthStore();

// what Google said about this person, kept for this tab by the store (see googleSignIn); nothing to complete without it
let saved = null;
try { saved = JSON.parse(sessionStorage.getItem('epsGoogleProfile') || 'null'); } catch { saved = null; }
if (!saved?.profileToken) router.replace('/login');
const profile = saved || { email: '' };

const form = reactive({ firstname: profile.firstname || '', lastname: profile.lastname || '', phoneNo: '' });
const errors = reactive({ firstname: '', lastname: '', phoneNo: '' });
const formError = ref('');
const loading = ref(false);

const other = () => { sessionStorage.removeItem('epsGoogleProfile'); router.push('/login'); };

const submit = async () => {
    formError.value = '';
    errors.firstname = form.firstname.trim() ? '' : t('completeProfile.required');
    errors.lastname = form.lastname.trim() ? '' : t('completeProfile.required');
    if (!form.phoneNo) errors.phoneNo = t('register.phoneRequired');
    else errors.phoneNo = /^(09|\+639)\d{9}$/.test(form.phoneNo) ? '' : t('register.phoneInvalid');
    if (errors.firstname || errors.lastname || errors.phoneNo) return;

    loading.value = true;
    try {
        await auth.googleComplete({ profileToken: profile.profileToken, firstname: form.firstname.trim(), lastname: form.lastname.trim(), phoneNo: form.phoneNo });
        router.push('/home');
    } catch (e) {
        const status = e.response?.status;
        if (status === 401 || status === 409) {
            // the 15 minutes ran out, or this Google account got an account meanwhile: start again from the sign-in page
            sessionStorage.removeItem('epsGoogleProfile');
            router.push('/login');
        } else {
            formError.value = e.response ? serverMessage(e.response.data?.errors?.[0]?.msg || e.response.data?.message, 'google.failed') : t('google.offline');
        }
    } finally {
        loading.value = false;
    }
};
</script>
