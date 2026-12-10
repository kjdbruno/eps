<template>
    <AuthShell
        :title="t('nav.survey')"
        :subtitle="t('pollPage.subtitle')"
        icon="bi-ui-checks"
    >
        <div class="pt-split">
            <div>
                <PollVote />
            </div>
            <SideInfo :title="t('pollPage.sideTitle')" :steps="SIDE_STEPS" icon="bi-ui-checks">
                <i18n-t keypath="pollPage.promo" tag="span">
                    <template #link><router-link to="/poll" class="text-primary">{{ t('pollPage.promoLink') }}</router-link></template>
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
import PollVote from 'src/components/PollVote.vue';

const { t } = useI18n();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`pollPage.step${n}Title`), text: t(`pollPage.step${n}Text`) })));
</script>
