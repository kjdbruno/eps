<template>
    <article class="bc" :class="{ 'bc--closed': state !== 'open' }" tabindex="0" role="button" @click="emit('open')" @keyup.enter="emit('open')">
        <div class="bc-top">
            <span class="bc-ico bc-ico--gold"><q-icon name="bi-ui-checks" /></span>
            <span class="pt-pill" :class="`pt-st-${state}`">{{ statusLabel(state) }}</span>
            <span v-if="item.hasVoted" class="pt-pill pt-st-info"><q-icon name="bi-check-lg" />{{ t('polls.youAnswered') }}</span>
            <span class="bc-when"><q-icon name="bi-clock" size="12px" />{{ closes(item) }}</span>
        </div>
        <h3 class="bc-title">{{ item.question }}</h3>
        <p v-if="item.description && !compact" class="bc-desc">{{ item.description }}</p>
        <div v-if="item.offices?.length && !compact" class="bc-tags">
            <span v-for="o in item.offices" :key="o.id" class="bc-tag">{{ o.alias || o.name }}</span>
        </div>
        <div class="bc-foot">
            <span class="bc-meta">
                <span><q-icon name="bi-list-ol" />{{ t('polls.questions', { n: item.questionCount || 1 }, item.questionCount || 1) }}</span>
                <span><q-icon name="bi-people" />{{ t('polls.responses', { n: item.totalVotes || 0 }, item.totalVotes || 0) }}</span>
            </span>
            <span class="bc-go" :class="{ 'bc-go--quiet': item.hasVoted || state !== 'open' }">{{ item.hasVoted || state !== 'open' ? t('polls.seeResults') : t('polls.answer') }} <q-icon name="bi-arrow-right" /></span>
        </div>
    </article>
</template>

<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { statusLabel } from 'src/i18n';
import { stateOf, useCloses } from 'src/composables/useBoard';

const props = defineProps({ item: { type: Object, required: true }, compact: { type: Boolean, default: false } });
const emit = defineEmits(['open']);
const { t } = useI18n();
const closes = useCloses();
const state = computed(() => stateOf(props.item));
</script>
