<template>
    <div class="tone-feedback">
        <SectionHero icon="bi-person" :eyebrow="t('account.eyebrow')" :title="t('account.title')" :subtitle="t('account.subtitle')" />

        <div class="acct-grid q-mt-md">
            <!-- name and contact number; the email is what they sign in with -->
            <form class="pt-card pt-pad acct-card" @submit.prevent="saveDetails">
                <div class="pt-h">{{ t('account.details') }}</div>
                <div class="acct-field">
                    <div class="acct-label">{{ t('account.email') }}</div>
                    <q-input :model-value="email" outlined rounded dense readonly :hint="t('account.emailNote')" />
                </div>
                <div class="acct-field q-mt-md">
                    <div class="acct-label">{{ t('account.firstname') }}</div>
                    <q-input v-model="firstname" outlined rounded dense maxlength="60" autocomplete="given-name" />
                </div>
                <div class="acct-field">
                    <div class="acct-label">{{ t('account.lastname') }}</div>
                    <q-input v-model="lastname" outlined rounded dense maxlength="60" autocomplete="family-name" />
                </div>
                <div class="acct-field">
                    <div class="acct-label">{{ t('account.phone') }}</div>
                    <q-input v-model="phoneNo" outlined rounded dense maxlength="15" inputmode="numeric" autocomplete="tel" />
                </div>
                <div v-if="detailsError" class="text-negative text-caption q-mb-sm">{{ detailsError }}</div>
                <q-card-actions class="pt-foot">
                    <q-btn type="submit" unelevated rounded no-caps color="primary" icon="bi-check2" :label="t('account.save')" :loading="saving" :disable="!loaded" />
                </q-card-actions>
            </form>

            <form class="pt-card pt-pad acct-card" @submit.prevent="changePassword">
                <div class="pt-h">{{ t('account.password') }}</div>
                <div class="acct-field">
                    <div class="acct-label">{{ t('account.current') }}</div>
                    <q-input v-model="currentPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense autocomplete="current-password">
                        <template #append><q-icon :name="showPassword ? 'bi-eye' : 'bi-eye-slash'" size="18px" class="cursor-pointer" @click="showPassword = !showPassword" /></template>
                    </q-input>
                </div>
                <div class="acct-field">
                    <div class="acct-label">{{ t('account.newPassword') }}</div>
                    <q-input v-model="newPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense autocomplete="new-password" :hint="t('account.hint')" />
                </div>
                <div class="acct-field q-mt-md">
                    <div class="acct-label">{{ t('account.confirm') }}</div>
                    <q-input v-model="confirmPassword" :type="showPassword ? 'text' : 'password'" outlined rounded dense autocomplete="new-password" />
                </div>
                <div v-if="googleLinked" class="text-caption text-grey-7 q-mb-sm">{{ t('account.googleHint') }}</div>
                <div v-if="passwordError" class="text-negative text-caption q-mb-sm">{{ passwordError }}</div>
                <q-card-actions class="pt-foot">
                    <q-btn type="submit" unelevated rounded no-caps color="primary" icon="bi-key" :label="t('account.change')" :loading="changing" />
                </q-card-actions>
            </form>
        </div>
    </div>
</template>

<script setup>
import { ref, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useQuasar } from 'quasar';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import SectionHero from 'src/components/SectionHero.vue';

const { t } = useI18n();
const $q = useQuasar();
const authStore = useAuthStore();

const email = ref(authStore.user?.email || '');
const firstname = ref(authStore.user?.firstname || '');
const lastname = ref(authStore.user?.lastname || '');
const phoneNo = ref(authStore.user?.phoneNo || '');
const googleLinked = ref(false);
const loaded = ref(false);
const saving = ref(false);
const detailsError = ref('');

const currentPassword = ref('');
const newPassword = ref('');
const confirmPassword = ref('');
const showPassword = ref(false);
const changing = ref(false);
const passwordError = ref('');

// the header shows the name from the stored session, so it is kept in step
const remember = (user) => {
    authStore.user = { ...authStore.user, ...user };
    localStorage.setItem('user', JSON.stringify(authStore.user));
};

onMounted(async () => {
    try {
        const { data } = await api.get('/citizen/profile');
        email.value = data.user.email || '';
        firstname.value = data.user.firstname || '';
        lastname.value = data.user.lastname || '';
        phoneNo.value = data.user.phoneNo || '';
        googleLinked.value = !!data.user.googleLinked;
        loaded.value = true;
    } catch (e) {
        detailsError.value = t('account.loadFail');
    }
});

const saveDetails = async () => {
    detailsError.value = '';
    const body = { firstname: firstname.value.trim(), lastname: lastname.value.trim(), phoneNo: phoneNo.value.trim() };
    if (!body.firstname || !body.lastname || !body.phoneNo) { detailsError.value = t('account.required'); return; }
    if (!/^\d{10,15}$/.test(body.phoneNo)) { detailsError.value = t('account.phoneBad'); return; }
    saving.value = true;
    try {
        const { data } = await api.post('/citizen/profile', body);
        remember({ firstname: data.user.firstname, lastname: data.user.lastname, phoneNo: data.user.phoneNo });
        $q.notify({ type: 'positive', message: t('account.saved') });
    } catch (e) {
        detailsError.value = t('account.saveFail');
    } finally {
        saving.value = false;
    }
};

const changePassword = async () => {
    passwordError.value = '';
    const next = newPassword.value;
    if (!currentPassword.value || !next || !confirmPassword.value) { passwordError.value = t('account.pwRequired'); return; }
    if (next.length < 8 || !/[A-Za-z]/.test(next) || !/\d/.test(next)) { passwordError.value = t('account.pwRules'); return; }
    if (next === currentPassword.value) { passwordError.value = t('account.pwSame'); return; }
    if (next !== confirmPassword.value) { passwordError.value = t('account.pwMismatch'); return; }
    changing.value = true;
    try {
        await api.post('/change-password', { currentPassword: currentPassword.value, newPassword: next });
        currentPassword.value = '';
        newPassword.value = '';
        confirmPassword.value = '';
        $q.notify({ type: 'positive', message: t('account.pwChanged') });
    } catch (e) {
        const res = e.response?.data;
        passwordError.value = res?.errors?.[0]?.path === 'currentPassword' ? t('account.pwWrong') : (res?.message || t('account.pwFail'));
    } finally {
        changing.value = false;
    }
};
</script>
