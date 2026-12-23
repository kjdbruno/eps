<template>
    <article class="tk" :class="`tk--${statusTone(item.status)}`" @click="emit('open')">
        <div class="tk-in">
            <div class="tk-tile">
                <b>{{ day }}</b>
                <small>{{ month }}</small>
            </div>
            <div class="tk-body">
                <div class="tk-top">
                    <span class="fr-ref">{{ item.referenceNo }}</span>
                    <span class="pt-pill" :class="`pt-st-${item.status}`">{{ statusLabel(item.status) }}</span>
                </div>
                <p v-if="item.content" class="tk-desc tk-desc--main">{{ item.content }}</p>

                <!-- how far it has gone -->
                <ol class="fr-track">
                    <li v-for="s in steps" :key="s.label" :class="`fr-${s.state}`"><i /><span>{{ s.label }}</span></li>
                </ol>

                <div class="tk-foot">
                    <span class="tk-meta">
                        <span v-if="offices.length"><q-icon name="bi-building" />{{ offices.join(' · ') }}</span>
                        <span v-if="due"><q-icon name="bi-calendar-event" />{{ t('card.due', { date: due }) }}</span>
                    </span>
                    <q-btn unelevated rounded no-caps color="primary" class="pt-go" icon-right="bi-arrow-right" :label="t('myFeedback.open')" />
                </div>
            </div>
        </div>
    </article>
</template>

<script setup>
import { computed } from 'vue';
import moment from 'moment';
import { useI18n } from 'vue-i18n';
import { statusLabel } from 'src/i18n';
import { feedbackSteps } from 'src/utils/feedbackProgress';
import { statusTone } from 'src/utils/statusTone';

const props = defineProps({ item: { type: Object, required: true } });
const emit = defineEmits(['open']);
const { t, locale } = useI18n();

const format = (value, how) => { void locale.value; return moment(value).format(how); };
const day = computed(() => format(props.item.createdAt, 'DD'));
const month = computed(() => format(props.item.createdAt, 'MMM YYYY'));
const steps = computed(() => { void locale.value; return feedbackSteps(props.item, t); });
const offices = computed(() => (props.item.complaintOffices || []).filter(co => co.isActive).map(co => co.office?.alias || co.office?.name).filter(Boolean));
const due = computed(() => (props.item.resolutionDeadline && !['completed', 'cancelled'].includes(props.item.status) ? format(props.item.resolutionDeadline, 'MMM DD, YYYY') : ''));
</script>
