<template>
    <!-- a recent feedback from a resident: no name, no reference number, nothing to open -->
    <article class="tk tk--static" :class="`tk--${statusTone(item.status)}`">
        <div class="tk-in">
            <div class="tk-tile">
                <q-icon name="bi-chat-quote" />
                <small>{{ ago(item.createdAt) }}</small>
            </div>
            <div class="tk-body">
                <div class="tk-top">
                    <span class="pt-pill" :class="`pt-st-${item.status}`">{{ t(`status.${item.status}`, item.status) }}</span>
                </div>
                <p class="tk-desc tk-desc--main tk-desc--long">{{ item.content }}</p>
                <div class="tk-foot">
                    <span class="tk-meta"><span><q-icon name="bi-building" />{{ item.offices?.length ? item.offices.join(' · ') : t('guestFeedback.cityOffices') }}</span></span>
                </div>
            </div>
        </div>
    </article>
</template>

<script setup>
import moment from 'moment';
import { useI18n } from 'vue-i18n';
import { statusTone } from 'src/utils/statusTone';

defineProps({ item: { type: Object, required: true } });
const { t, locale } = useI18n();
// reading locale makes the screen redraw the time when the language is switched
const ago = (time) => { void locale.value; return moment(time).fromNow(); };
</script>
