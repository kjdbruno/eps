<template>
    <article class="bc" :class="{ 'bc--closed': state !== 'open' }" tabindex="0" role="button" @click="emit('open')" @keyup.enter="emit('open')">
        <div class="bc-top">
            <span class="bc-ico"><q-icon name="bi-chat-left-text" /></span>
            <span class="pt-pill" :class="`pt-st-${state}`">{{ statusLabel(state) }}</span>
            <span class="bc-when"><q-icon name="bi-clock" size="12px" />{{ closes(item) }}</span>
        </div>
        <h3 class="bc-title">{{ item.title }}</h3>
        <p v-if="item.description && !compact" class="bc-desc">{{ item.description }}</p>
        <div v-if="item.offices?.length && !compact" class="bc-tags">
            <span v-for="o in item.offices" :key="o.id" class="bc-tag">{{ o.alias || o.name }}</span>
        </div>
        <div class="bc-foot">
            <span class="bc-meta"><span><q-icon name="bi-chat-dots" />{{ t('discussions.comments', { n: item.commentCount || 0 }, item.commentCount || 0) }}</span></span>
            <span class="bc-go">{{ state === 'open' ? t('discussions.joinIn') : t('discussions.read') }} <q-icon name="bi-arrow-right" /></span>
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
