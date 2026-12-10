<template>
    <AuthShell
        :title="t('nav.discussion')"
        :subtitle="t('discussionPage.subtitle')"
        icon="bi-chat-left-text"
    >
        <div class="pt-split">
            <div>
                <DiscussionThread />
            </div>
            <SideInfo :title="t('discussionPage.sideTitle')" :steps="SIDE_STEPS" icon="bi-bar-chart-line">
                <i18n-t keypath="discussionPage.promo" tag="span">
                    <template #link><router-link to="/poll" class="text-primary">{{ t('discussionPage.promoLink') }}</router-link></template>
                </i18n-t>
            </SideInfo>
        </div>
    </AuthShell>
</template>

<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import AuthShell from 'src/components/AuthShell.vue';
import SideInfo from 'src/components/SideInfo.vue';
import DiscussionThread from 'src/components/DiscussionThread.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`discussionPage.step${n}Title`), text: t(`discussionPage.step${n}Text`) })));
</script>
