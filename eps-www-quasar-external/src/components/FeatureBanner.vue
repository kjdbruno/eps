<template>
    <div v-if="!features.on(feature)" class="fb" role="status">
        <q-icon name="bi-lock" size="20px" class="fb-ic" />
        <div>
            <div class="fb-title">{{ t('featureOff.title', { name }) }}</div>
            <div class="fb-text">{{ t('featureOff.text') }}</div>
        </div>
    </div>
</template>

<script setup>
import { useI18n } from 'vue-i18n';
import { useFeaturesStore } from 'src/stores/features-store';

// Shown above a part of the system the Superadmin switched off (Preference > Features in the staff app): everything can still be
// read, nothing new can be added. The server refuses the writes; the buttons are disabled with `features.on(...)` where they are.
defineProps({ feature: { type: String, required: true }, name: { type: String, required: true } });
const { t } = useI18n();
const features = useFeaturesStore();
</script>

<style scoped>
.fb { display: flex; align-items: flex-start; gap: 12px; margin: 0 0 16px; padding: 12px 16px; background: #FFF6E0; border: 1px solid #F3DC9B; border-radius: 16px; color: #6B4E00; }
.fb-ic { margin-top: 2px; flex: none; }
.fb-title { font-size: 14px; font-weight: 700; }
.fb-text { margin-top: 2px; font-size: 13px; line-height: 1.45; }
</style>
