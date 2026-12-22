<template>
    <div class="fo">
        <span class="fo-ic"><q-icon name="bi-pause-circle" size="34px" /></span>
        <div class="fo-title">{{ t('featureOff.title', { name }) }}</div>
        <div class="fo-text">{{ t('featureOff.text') }}</div>
        <q-btn rounded unelevated no-caps color="primary" :label="t('featureOff.back')" :to="authStore.isAuthenticated ? '/home' : '/'" class="q-mt-md" />
    </div>
</template>

<script setup>
import { useI18n } from 'vue-i18n';
import { useAuthStore } from 'src/stores/auth-store';

// Shown in place of a page whose part of the system the Superadmin switched off (Preference > Features in the staff app).
defineProps({ name: { type: String, required: true } });
const { t } = useI18n();
const authStore = useAuthStore();
</script>

<style scoped>
.fo { max-width: 520px; margin: 48px auto; padding: 34px 28px; text-align: center; background: #fff; border: 1px solid #E3EAF4; border-radius: 28px; box-shadow: 0 0 0 1px #E6ECF5, 0 4px 24px rgba(16, 32, 64, .12); }
.fo-ic { display: inline-flex; align-items: center; justify-content: center; width: 68px; height: 68px; border-radius: 50%; background: #EAF1FC; color: #204888; }
.fo-title { margin-top: 14px; font-size: 20px; font-weight: 700; color: #16233A; }
.fo-text { margin-top: 6px; font-size: 14px; line-height: 1.5; color: #5A6A86; }
</style>
