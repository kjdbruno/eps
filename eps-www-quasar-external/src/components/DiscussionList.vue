<template>
    <div class="lp tone-discussion">
        <PageBanner
            :art="DiscussionIllustration" :eyebrow="authed ? t('discussions.eyebrow') : t('list.openEyebrowGuest')" :title="t('discussions.title')"
            :subtitle="authed ? t('discussions.subtitle') : t('discussions.subtitleGuest')"
        >
            <template v-if="!authed">
                <q-btn unelevated rounded no-caps color="primary" class="pt-act" icon="bi-box-arrow-in-right" :label="t('discussions.signInJoin')" to="/login" />
                <q-btn flat rounded no-caps color="primary" class="pt-act" icon="bi-person-plus" :label="t('list.createAccount')" to="/register" />
            </template>
        </PageBanner>

        <div class="hm-wrap lp-body">
            <FeatureBanner feature="discussion" :name="t('nav.discussion')" />
            <div class="lp-grid">
                <div class="lp-main">
                    <ListToolbar
                        v-model:filter="filter" v-model:search="search" v-model:sort="sort" :tabs="tabs" :sorts="sorts"
                        :placeholder="t('discussions.searchPlaceholder')" :shown="filteredDiscussions.length" :total="discussions.length" :loading="loading" refreshable @refresh="loadDiscussions"
                    />

                    <ListSkeleton v-if="loading && !discussions.length" />

                    <div v-else-if="!discussions.length" class="pt-card pt-empty">
                        <div class="pt-empty-ico"><q-icon name="bi-chat-left-text" /></div>
                        <div class="pt-empty-t">{{ t('discussions.emptyTitle') }}</div>
                        <div>{{ t('discussions.emptyText') }}</div>
                    </div>

                    <div v-else-if="!filteredDiscussions.length" class="pt-card pt-empty">
                        <div class="pt-empty-ico"><q-icon name="bi-funnel" /></div>
                        <div class="pt-empty-t">{{ t('list.noMatchTitle') }}</div>
                        <div>{{ t('discussions.noMatchText') }}</div>
                        <q-btn flat rounded no-caps color="primary" class="pt-act q-mt-md" icon="bi-x-lg" :label="t('list.clear')" @click="filter = ''; search = ''" />
                    </div>

                    <div v-else class="bc-grid bc-grid--one">
                        <DiscussionCard v-for="d in filteredDiscussions" :key="d.id" :item="d" @open="openDetail(d.id)" />
                    </div>
                </div>

                <aside class="lp-aside">
                    <SideInfo :title="t('discussions.why')" :steps="SIDE_STEPS" icon="bi-file-earmark-text">
                        <i18n-t keypath="discussions.sideNote" tag="span">
                            <template #link><router-link :to="authed ? '/home/complaint?action=file' : '/file-complaint'" class="text-primary">{{ t('nav.fileFeedback') }}</router-link></template>
                        </i18n-t>
                    </SideInfo>
                    <HelpCard />
                </aside>
            </div>
        </div>

        <!-- Detail — a modal (not a page navigation). Refreshing the list on close (@hide) matters
             because the modal never unmounts, so a new comment's updated count would otherwise only
             show after a manual page reload. -->
        <q-dialog v-model="detailDialog" persistent class="dialog" @hide="loadDiscussions">
            <q-card class="tone-discussion">
                <q-card-section class="row items-center no-wrap">
                    <div>
                        <div class="text-caption">{{ t('discussions.dialogCaption') }}</div>
                        <div class="text-h5 text-uppercase">{{ t('discussions.dialogTitle') }}</div>
                    </div>
                    <q-space />
                    <q-btn unelevated round flat icon="bi-x-circle" v-close-popup />
                </q-card-section>
                <q-card-section class="col scroll bg-accent">
                    <DiscussionThread :id="selectedId" hide-back />
                </q-card-section>
            </q-card>
        </q-dialog>
    </div>
</template>

<script setup>
import FeatureBanner from 'src/components/FeatureBanner.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { stateOf as state } from 'src/composables/useBoard';
import { api } from 'src/boot/axios';
import DiscussionThread from 'src/components/DiscussionThread.vue';
import PageBanner from 'src/components/PageBanner.vue';
import ListToolbar from 'src/components/ListToolbar.vue';
import ListSkeleton from 'src/components/ListSkeleton.vue';
import HelpCard from 'src/components/HelpCard.vue';
import DiscussionIllustration from 'src/components/illustrations/DiscussionIllustration.vue';
import DiscussionCard from 'src/components/DiscussionCard.vue';
import SideInfo from 'src/components/SideInfo.vue';
import { useAuthStore } from 'src/stores/auth-store';

const route = useRoute();
const { t } = useI18n();
const features = useFeaturesStore();
const basePath = computed(() => (route.path.startsWith('/home') ? '/home' : ''));

const detailDialog = ref(false);
const selectedId = ref(null);
const openDetail = (id) => {
    selectedId.value = id;
    detailDialog.value = true;
};

const loading = ref(false);
const discussions = ref([]);

const search = ref('');
const filter = ref('');
const sort = ref('latest');
const sorts = computed(() => [
    { value: 'latest', label: t('list.sortLatest') },
    { value: 'closing', label: t('list.sortClosing') },
    { value: 'popular', label: t('discussions.sortPopular') },
]);
// closing soonest first: what is still open and has a date, then what has no date, then what is closed
const closingRank = (item) => (state(item) !== 'open' ? Infinity : (item.expiresAt ? new Date(item.expiresAt).getTime() : Number.MAX_SAFE_INTEGER));
const sorted = (list) => {
    if (sort.value === 'closing') return [...list].sort((a, b) => (closingRank(a) > closingRank(b) ? 1 : closingRank(a) < closingRank(b) ? -1 : 0));
    if (sort.value === 'popular') return [...list].sort((a, b) => (b.commentCount || 0) - (a.commentCount || 0));
    return list;
};

const AuthStore = useAuthStore();
const authed = computed(() => AuthStore.isAuthenticated);
// signed in, the step about signing in says what matters after it
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => (authed.value && n === 2 ? 'step2Member' : `step${n}`)).map(k => ({ title: t(`discussions.${k}Title`), text: t(`discussions.${k}Text`) })));
// the filters, each with how many it holds
const tabs = computed(() => [
    { value: '', label: t('list.fAll'), count: countOf('') },
    { value: 'open', label: t('list.fOpen'), count: countOf('open') },
    { value: 'closed', label: t('list.fClosed'), count: countOf('closed') },
]);
const inGroup = (d, value) => !value || (value === 'open' ? state(d) === 'open' : state(d) !== 'open');
const countOf = (value) => discussions.value.filter(d => inGroup(d, value)).length;
const filteredDiscussions = computed(() => {
    const term = search.value.trim().toLowerCase();
    return sorted(discussions.value.filter(d =>
        inGroup(d, filter.value) &&
        (!term || (d.title || '').toLowerCase().includes(term) || (d.description || '').toLowerCase().includes(term))
    ));
});

const loadDiscussions = async ({ quiet = false } = {}) => {
    if (!quiet) loading.value = true;
    try {
        const response = await api.get('/discussion');
        discussions.value = response.data.data || [];
    } catch (e) {
        console.error(e);
    } finally {
        loading.value = false;
    }
};

onMounted(() => loadDiscussions());

// a discussion opened, closed or commented on anywhere shows here without reloading the page
useLiveRefresh(['discussion'], () => loadDiscussions({ quiet: true }));
</script>
