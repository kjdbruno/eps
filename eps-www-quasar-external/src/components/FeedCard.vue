<template>
    <!-- a recent feedback from a resident: no name, no reference number, nothing to open -->
    <article class="bc bc--static">
        <div class="bc-top">
            <span class="bc-ico"><q-icon name="bi-chat-quote" /></span>
            <span class="pt-pill" :class="`pt-st-${item.status}`">{{ t(`status.${item.status}`, item.status) }}</span>
            <span class="bc-when"><q-icon name="bi-clock" size="12px" />{{ ago(item.createdAt) }}</span>
        </div>
        <p class="bc-desc bc-desc--more">{{ item.content }}</p>
        <div class="bc-foot">
            <span class="bc-meta"><span><q-icon name="bi-building" />{{ item.offices?.length ? item.offices.join(' · ') : t('guestFeedback.cityOffices') }}</span></span>
        </div>
    </article>
</template>

<script setup>
import moment from 'moment';
import { useI18n } from 'vue-i18n';

defineProps({ item: { type: Object, required: true } });
const { t, locale } = useI18n();
// reading locale makes the screen redraw the time when the language is switched
const ago = (time) => { void locale.value; return moment(time).fromNow(); };
</script>
