<template>
    <article class="tk" :class="state === 'open' ? 'tk--gold' : 'tk--off'" @click="emit('open')">
        <div class="tk-in">
            <div class="tk-tile">
                <q-icon v-if="when.icon" :name="when.icon" />
                <b v-else>{{ when.big }}</b>
                <small>{{ when.text }}</small>
            </div>
            <div class="tk-body">
                <div class="tk-top">
                    <span class="tk-kind"><q-icon name="bi-ui-checks" />{{ t('nav.survey') }}</span>
                    <span v-for="o in item.offices || []" :key="o.id" class="tk-tag">{{ o.alias || o.name }}</span>
                    <span v-if="item.hasVoted" class="pt-pill pt-st-info"><q-icon name="bi-check-lg" />{{ t('polls.youAnswered') }}</span>
                </div>
                <h3 class="tk-title">{{ item.question }}</h3>
                <p v-if="item.description && !compact" class="tk-desc">{{ item.description }}</p>
                <div class="tk-foot">
                    <span class="tk-meta">
                        <span><q-icon name="bi-list-ol" />{{ t('polls.questions', { n: item.questionCount || 1 }, item.questionCount || 1) }}</span>
                        <span><q-icon name="bi-people" />{{ t('polls.responses', { n: item.totalVotes || 0 }, item.totalVotes || 0) }}</span>
                    </span>
                    <q-btn v-if="canAnswer" unelevated rounded no-caps color="primary" class="pt-go" icon-right="bi-arrow-right" :label="t('polls.answer')" />
                    <q-btn v-else flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('polls.seeResults')" />
                </div>
            </div>
        </div>
    </article>
</template>

<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { stateOf, useCountdown } from 'src/composables/useBoard';

const props = defineProps({ item: { type: Object, required: true }, compact: { type: Boolean, default: false } });
const emit = defineEmits(['open']);
const { t } = useI18n();
const countdown = useCountdown();
const state = computed(() => stateOf(props.item));
const when = computed(() => countdown(props.item));
const canAnswer = computed(() => state.value === 'open' && !props.item.hasVoted);
</script>
