<template>
    <div class="ls" role="group" :aria-label="t('common.language')" :class="{ 'ls--block': block }">
        <q-icon name="bi-translate" size="15px" class="ls-ico" />
        <button
            v-for="l in LOCALES" :key="l.code" type="button" class="ls-btn" :class="{ 'ls-btn--on': locale === l.code }"
            :aria-pressed="locale === l.code" :title="l.label" @click="setLocale(l.code)"
        >{{ l.short }}</button>
    </div>
</template>

<script setup>
import { useI18n } from 'vue-i18n';
import { LOCALES, setLocale } from 'src/i18n';

// The switch between English and Filipino. The choice is remembered on this device (see src/i18n/index.js).
//   block  fills the width (in the mobile drawer)
defineProps({ block: { type: Boolean, default: false } });
const { t, locale } = useI18n();
</script>

<style scoped>
.ls { display: inline-flex; align-items: center; gap: 2px; padding: 3px; border: 1px solid #D5DEEC; border-radius: 99px; background: #fff; }
.ls--block { display: flex; justify-content: center; }
.ls-ico { margin: 0 4px 0 6px; color: #6B7A99; }
.ls-btn { min-width: 38px; padding: 4px 10px; border: 0; border-radius: 99px; background: transparent; color: #4C5C79; font: inherit; font-size: 12px; font-weight: 800; letter-spacing: .04em; cursor: pointer; }
.ls-btn:hover { background: #EEF3FB; }
.ls-btn--on, .ls-btn--on:hover { background: var(--q-primary); color: #fff; }
</style>
