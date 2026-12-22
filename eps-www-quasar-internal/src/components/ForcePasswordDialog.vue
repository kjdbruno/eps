<template>
    <q-dialog :model-value="needed" persistent no-esc-dismiss no-backdrop-dismiss class="fp-dialog">
        <q-card class="fp-card">
            <!-- the hero band, like every dialog of the app -->
            <q-card-section class="fp-hero">
                <div class="fp-lock"><q-icon name="bi-shield-lock" size="26px" /></div>
                <div class="col">
                    <div class="fp-eyebrow">first login</div>
                    <div class="fp-title">Choose your own password</div>
                </div>
            </q-card-section>

            <q-card-section class="fp-body">
                <div class="fp-why">
                    <q-icon name="bi-info-circle" size="16px" />
                    <span>
                        Your account started with a password that others know{{ isStaff ? ' (it is the same as your username)' : '' }}.
                        Choose one that only you know before you continue.
                    </span>
                </div>

                <div class="fp-cap" :class="{ 'fp-cap--bad': errors.currentPassword }">
                    {{ errors.currentPassword || (isStaff ? 'Current password (your username)' : 'Current password (the one in your email)') }}
                </div>
                <q-input 
                    v-model="form.currentPassword" :type="show.current ? 'text' : 'password'" outlined dense autocomplete="current-password"
                    placeholder="The password you have now" :error="!!errors.currentPassword" no-error-icon hide-bottom-space class="fp-field" @keyup.enter="save"
                >
                    <template #prepend><q-icon name="bi-key" size="16px" /></template>
                    <template #append><q-icon :name="show.current ? 'bi-eye-slash' : 'bi-eye'" size="16px" class="cursor-pointer" @click="show.current = !show.current" /></template>
                </q-input>

                <div class="fp-cap fp-gap" :class="{ 'fp-cap--bad': errors.newPassword }">{{ errors.newPassword || 'New password' }}</div>
                <q-input 
                    v-model="form.newPassword" :type="show.next ? 'text' : 'password'" outlined dense autocomplete="new-password"
                    placeholder="At least 8 characters" :error="!!errors.newPassword" no-error-icon hide-bottom-space class="fp-field" @keyup.enter="save"
                >
                    <template #prepend><q-icon name="bi-lock" size="16px" /></template>
                    <template #append><q-icon :name="show.next ? 'bi-eye-slash' : 'bi-eye'" size="16px" class="cursor-pointer" @click="show.next = !show.next" /></template>
                </q-input>

                <!-- how strong it is -->
                <div class="fp-meter" :class="`fp-meter--${strength.level}`">
                    <div class="fp-meter-bars"><span /><span /><span /></div>
                    <b>{{ form.newPassword ? strength.label : 'Strength' }}</b>
                </div>

                <div class="fp-cap fp-gap" :class="{ 'fp-cap--bad': errors.confirm }">{{ errors.confirm || 'Type the new password again' }}</div>
                <q-input 
                    v-model="form.confirm" :type="show.next ? 'text' : 'password'" outlined dense autocomplete="new-password"
                    placeholder="The same password" :error="!!errors.confirm" no-error-icon hide-bottom-space class="fp-field" @keyup.enter="save"
                >
                    <template #prepend><q-icon name="bi-shield-check" size="16px" /></template>
                </q-input>

                <!-- what it takes, ticking off as you type -->
                <div class="fp-rules">
                    <div v-for="r in rules" :key="r.label" class="fp-rule" :class="{ 'fp-rule--ok': r.ok }">
                        <q-icon :name="r.ok ? 'bi-check-circle-fill' : 'bi-circle'" size="14px" />
                        <span>{{ r.label }}</span>
                    </div>
                </div>
            </q-card-section>

            <q-card-actions align="between" class="fp-foot">
                <q-btn flat no-caps color="grey-8" icon="bi-box-arrow-left" label="Log out" @click="authStore.logout()" />
                <q-btn unelevated no-caps color="primary" icon="bi-check2" label="Save my password" :loading="loading" :disable="!ready" @click="save">
                    <q-tooltip v-if="!ready">Fill in the three boxes and meet the rules above</q-tooltip>
                </q-btn>
            </q-card-actions>
        </q-card>
    </q-dialog>
</template>

<script setup>
import { computed, reactive, ref } from 'vue';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import { Toast } from 'src/boot/sweetalert';
import { USER_KEY } from 'src/utils/appBase';

// Shown, and impossible to dismiss, for an account that still has the password it was given (a seeded one: see
// User.mustChangePassword in the API). The API refuses everything else until it is changed, so there is nothing to
// use behind it anyway.
const authStore = useAuthStore();
const needed = computed(() => !!authStore.user?.mustChangePassword);
const isStaff = computed(() => authStore.user?.role !== 'citizen');

const loading = ref(false);
const form = reactive({ currentPassword: '', newPassword: '', confirm: '' });
const errors = reactive({ currentPassword: '', newPassword: '', confirm: '' });
const show = reactive({ current: false, next: false });

// the rules, shown as a list that ticks itself off
const rules = computed(() => [
    { label: '8 to 72 characters', ok: form.newPassword.length >= 8 && form.newPassword.length <= 72 },
    { label: 'A letter and a number', ok: /[A-Za-z]/.test(form.newPassword) && /\d/.test(form.newPassword) },
    { label: 'Different from the current password', ok: !!form.newPassword && form.newPassword !== form.currentPassword },
    { label: 'Both new passwords match', ok: !!form.confirm && form.confirm === form.newPassword },
]);
const ready = computed(() => !!form.currentPassword && rules.value.every(r => r.ok));

// weak / fair / strong: length plus a mix of lower case, upper case, digits and symbols (the API only demands 8 characters)
const strength = computed(() => {
    const p = form.newPassword;
    if (!p) return { level: 'none', label: '' };
    const mix = [/[a-z]/, /[A-Z]/, /\d/, /[^A-Za-z0-9]/].filter(r => r.test(p)).length;
    const score = (p.length >= 8 ? 1 : 0) + (p.length >= 12 ? 1 : 0) + (mix >= 3 ? 1 : 0) + (mix >= 4 ? 1 : 0);
    if (p.length < 8 || score <= 1) return { level: 'weak', label: 'Weak' };
    return score >= 3 ? { level: 'strong', label: 'Strong' } : { level: 'fair', label: 'Fair' };
});

const validate = () => {
    errors.currentPassword = form.currentPassword ? '' : 'Your current password is required.';
    errors.newPassword = form.newPassword.length < 8 ? 'The new password must be at least 8 characters.'
        : form.newPassword === form.currentPassword ? 'Choose a password different from the current one.' : '';
    errors.confirm = form.confirm === form.newPassword ? '' : 'The two passwords do not match.';
    return !errors.currentPassword && !errors.newPassword && !errors.confirm;
};

const save = async () => {
    if (!validate()) return;
    loading.value = true;
    try {
        await api.post('/change-password', { currentPassword: form.currentPassword, newPassword: form.newPassword });
        authStore.user = { ...authStore.user, mustChangePassword: false };
        localStorage.setItem(USER_KEY, JSON.stringify(authStore.user));
        Object.assign(form, { currentPassword: '', newPassword: '', confirm: '' });
        Toast.fire({ icon: 'success', html: '<div class="text-h6 text-bold text-uppercase">saved!</div><div class="text-caption">Your password was changed.</div>' });
    } catch (error) {
        const fieldErrors = error.response?.data?.errors;
        if (Array.isArray(fieldErrors) && fieldErrors.length) {
            fieldErrors.forEach((e) => { if (e.path in errors) errors[e.path] = e.msg; });
        } else {
            Toast.fire({ icon: 'error', html: `<div class="text-h6 text-bold text-uppercase">error!</div><div class="text-caption">${error.response?.data?.message || 'Unable to change the password.'}</div>` });
        }
    } finally {
        loading.value = false;
    }
};
</script>

<style scoped>
.fp-card.fp-card { width: 640px; max-width: 94vw !important; border-radius: 16px; overflow: hidden; }

.fp-hero {
    display: flex; align-items: center; gap: 14px; padding: 20px 24px;
    background: linear-gradient(135deg, #00306B 0%, var(--q-primary) 100%); color: #fff;
}
.fp-lock {
    flex: none; width: 48px; height: 48px; border-radius: 14px; display: flex; align-items: center; justify-content: center;
    background: rgba(255, 255, 255, .16); color: #fff;
}
.fp-eyebrow { font-size: 11px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase; opacity: .85; }
.fp-title { font-size: 19px; font-weight: 700; line-height: 1.25; }

.fp-body { padding: 18px 24px 4px; }
.fp-why {
    display: flex; gap: 10px; margin-bottom: 18px; padding: 10px 12px; border-radius: 10px;
    background: #F6F9FC; border: 1px solid #E3EAF4; font-size: 12.5px; line-height: 1.5; color: #4C5C79;
}
.fp-why .q-icon { flex: none; margin-top: 2px; color: #8493AC; }

.fp-cap { margin-bottom: 6px; font-size: 11px; font-weight: 600; letter-spacing: .06em; text-transform: uppercase; color: #8493AC; }
.fp-cap--bad { color: #C0392B; }
.fp-gap { margin-top: 14px; }
.fp-field :deep(.q-field__control) { border-radius: 4px; background: #fff; }
.fp-field :deep(.q-field__control:before) { border-color: #DCE4F0; }
.fp-field :deep(.q-icon) { color: #8493AC; }

.fp-meter { display: flex; align-items: center; gap: 10px; margin-top: 8px; font-size: 11px; color: #8493AC; }
.fp-meter-bars { flex: 1; display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; }
.fp-meter-bars span { height: 4px; border-radius: 4px; background: #E3EAF4; transition: background .2s; }
.fp-meter b { flex: none; min-width: 64px; text-align: right; font-weight: 700; letter-spacing: .04em; text-transform: uppercase; }
.fp-meter--weak .fp-meter-bars span:nth-child(1) { background: #C0392B; }
.fp-meter--weak b { color: #C0392B; }
.fp-meter--fair .fp-meter-bars span:nth-child(-n+2) { background: #D99100; }
.fp-meter--fair b { color: #D99100; }
.fp-meter--strong .fp-meter-bars span { background: #1C8A3B; }
.fp-meter--strong b { color: #1C8A3B; }

.fp-rules { display: flex; flex-direction: column; gap: 6px; margin-top: 16px; padding: 12px 14px; border-radius: 10px; background: #F6F9FC; }
.fp-rule { display: flex; align-items: center; gap: 8px; font-size: 12.5px; color: #8493AC; }
.fp-rule--ok { color: #1C8A3B; }

.fp-foot { padding: 14px 20px 18px; }
</style>

<style>
/* behind the dialog: only a blur and a tint, so nothing of the page (names, numbers, menus) can be read through it.
   Not scoped: Quasar puts the backdrop outside this component. */
.fp-dialog .q-dialog__backdrop { background: rgba(14, 32, 72, .62); backdrop-filter: blur(34px) saturate(.7); -webkit-backdrop-filter: blur(34px) saturate(.7); }
</style>
