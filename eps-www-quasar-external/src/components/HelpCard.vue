<template>
    <!-- where to write when the page does not answer it -->
    <div class="lp-help">
        <q-icon name="bi-envelope" />
        <div>
            <b>{{ t('landing.needHand') }}</b>
            <small>{{ t('landing.writeUs', { email: 'cicto@sanfernandocity.gov.ph' }) }}</small>
        </div>
    </div>
</template>

<script setup>
import { useI18n } from 'vue-i18n';

const { t } = useI18n();
</script>
