<template>
    <article class="bc fr" :class="{ 'bc--closed': item.status === 'cancelled' }" tabindex="0" role="button" @click="emit('open')" @keyup.enter="emit('open')">
        <div class="bc-top">
            <span class="fr-ref">{{ item.referenceNo }}</span>
            <span class="pt-pill" :class="`pt-st-${item.status}`">{{ statusLabel(item.status) }}</span>
            <span class="bc-when"><q-icon name="bi-clock" size="12px" />{{ t('myFeedback.filedOn', { date: date(item.createdAt) }) }}</span>
        </div>
        <p v-if="item.content" class="bc-desc fr-desc">{{ item.content }}</p>

        <!-- how far it has gone -->
        <ol class="fr-track">
            <li v-for="s in steps" :key="s.label" :class="`fr-${s.state}`"><i /><span>{{ s.label }}</span></li>
        </ol>

        <div class="bc-foot">
            <span class="bc-meta">
                <span v-if="offices.length"><q-icon name="bi-building" />{{ offices.join(' · ') }}</span>
                <span v-if="due"><q-icon name="bi-calendar-event" />{{ t('card.due', { date: due }) }}</span>
            </span>
            <span class="bc-go">{{ t('myFeedback.open') }} <q-icon name="bi-arrow-right" /></span>
        </div>
    </article>
</template>

<script setup>
import { computed } from 'vue';
import moment from 'moment';
import { useI18n } from 'vue-i18n';
import { statusLabel } from 'src/i18n';
import { feedbackSteps } from 'src/utils/feedbackProgress';

const props = defineProps({ item: { type: Object, required: true } });
const emit = defineEmits(['open']);
const { t, locale } = useI18n();

const date = (value) => { void locale.value; return moment(value).format('MMM DD, YYYY'); };
const steps = computed(() => { void locale.value; return feedbackSteps(props.item, t); });
const offices = computed(() => (props.item.complaintOffices || []).filter(co => co.isActive).map(co => co.office?.alias || co.office?.name).filter(Boolean));
const due = computed(() => (props.item.resolutionDeadline && !['completed', 'cancelled'].includes(props.item.status) ? date(props.item.resolutionDeadline) : ''));
</script>
