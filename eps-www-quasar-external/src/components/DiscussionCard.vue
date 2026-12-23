<template>
    <article class="tk" :class="state === 'open' ? 'tk--blue' : 'tk--off'" @click="emit('open')">
        <div class="tk-in">
            <div class="tk-tile">
                <q-icon v-if="when.icon" :name="when.icon" />
                <b v-else>{{ when.big }}</b>
                <small>{{ when.text }}</small>
            </div>
            <div class="tk-body">
                <div class="tk-top">
                    <span class="tk-kind"><q-icon name="bi-chat-left-text" />{{ t('nav.discussion') }}</span>
                    <span v-for="o in item.offices || []" :key="o.id" class="tk-tag">{{ o.alias || o.name }}</span>
                </div>
                <h3 class="tk-title">{{ item.title }}</h3>
                <p v-if="item.description && !compact" class="tk-desc">{{ item.description }}</p>
                <div class="tk-foot">
                    <span class="tk-meta">
                        <span><q-icon name="bi-chat-dots" />{{ t('discussions.comments', { n: item.commentCount || 0 }, item.commentCount || 0) }}</span>
                    </span>
                    <q-btn v-if="state === 'open'" unelevated rounded no-caps color="primary" class="pt-go" icon-right="bi-arrow-right" :label="t('discussions.joinIn')" />
                    <q-btn v-else flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('discussions.read')" />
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
</script>
