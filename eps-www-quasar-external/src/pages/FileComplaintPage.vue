<template>
    <AuthShell bare>
        <div class="lp tone-feedback">
            <PageBanner :art="ComplaintIllustration" :eyebrow="t('guestFeedback.eyebrow')" :title="t('nav.feedback')" :subtitle="t('guestFeedback.subtitle')">
                <q-btn unelevated rounded no-caps color="primary" class="pt-act" icon="bi-box-arrow-in-right" :label="t('guestFeedback.signInToFile')" to="/login" />
                <q-btn flat rounded no-caps color="primary" class="pt-act" icon="bi-person-plus" :label="t('guestFeedback.createAccount')" to="/register" />
            </PageBanner>

            <div class="hm-wrap lp-body">
                <FeatureBanner feature="feedback" :name="t('nav.feedback')" />
                <div class="lp-grid">
                    <div class="lp-main">
                        <div class="lp-head">
                            <div>
                                <h2>{{ t('guestFeedback.happening') }}</h2>
                                <p>{{ t('guestFeedback.happeningSub') }}</p>
                            </div>
                            <q-btn flat rounded no-caps color="primary" class="pt-more" icon-right="bi-shuffle" :label="t('guestFeedback.showOthers')" :loading="loading" @click="load" />
                        </div>

                        <ListSkeleton v-if="loading && !items.length" />

                        <div v-else-if="!items.length" class="pt-card pt-empty">
                            <div class="pt-empty-ico"><q-icon name="bi-chat-left-text" /></div>
                            <div class="pt-empty-t">{{ t('guestFeedback.noneTitle') }}</div>
                            <div>{{ t('guestFeedback.noneText') }}</div>
                        </div>

                        <div v-else class="bc-grid">
                            <FeedCard v-for="(f, i) in items" :key="i" :item="f" />
                        </div>
                    </div>

                    <aside class="lp-aside">
                        <SideInfo :title="t('guestFeedback.sideTitle')" :steps="SIDE_STEPS" icon="bi-incognito">{{ t('guestFeedback.sideNote') }}</SideInfo>
                        <HelpCard />
                    </aside>
                </div>
            </div>
        </div>
    </AuthShell>
</template>

<script setup>
import FeatureBanner from 'src/components/FeatureBanner.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';
import PageBanner from 'src/components/PageBanner.vue';
import ListSkeleton from 'src/components/ListSkeleton.vue';
import HelpCard from 'src/components/HelpCard.vue';
import ComplaintIllustration from 'src/components/illustrations/ComplaintIllustration.vue';
import FeedCard from 'src/components/FeedCard.vue';
import SideInfo from 'src/components/SideInfo.vue';

const { t } = useI18n();
const features = useFeaturesStore();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`guestFeedback.step${n}Title`), text: t(`guestFeedback.step${n}Text`) })));

const router = useRouter();
const authStore = useAuthStore();

const items = ref([]);
const loading = ref(false);

// a few random, recent ones — "Show others" draws a new set
const load = async () => {
    loading.value = true;
    try {
        const response = await api.get('/complaint/public/feed', { params: { limit: 6 } });
        items.value = response.data.data || [];
    } catch (e) {
        console.error(e);
    } finally {
        loading.value = false;
    }
};

onMounted(() => {
    // someone who is signed in files from their own page
    if (authStore.isAuthenticated) {
        router.replace('/home/complaint?action=file');
        return;
    }
    load();
});
</script>
