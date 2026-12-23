<template>
    <div class="lp tone-survey">
        <PageBanner
            :art="PollIllustration" :eyebrow="authed ? t('polls.eyebrow') : t('list.openEyebrowGuest')" :title="t('polls.title')"
            :subtitle="authed ? t('polls.subtitle') : t('polls.subtitleGuest')"
        >
            <template v-if="!authed">
                <q-btn unelevated rounded no-caps color="primary" class="pt-act" icon="bi-box-arrow-in-right" :label="t('polls.signInAnswer')" to="/login" />
                <q-btn flat rounded no-caps color="primary" class="pt-act" icon="bi-person-plus" :label="t('list.createAccount')" to="/register" />
            </template>
        </PageBanner>

        <div class="hm-wrap lp-body">
            <FeatureBanner feature="survey" :name="t('nav.survey')" />
            <div class="lp-grid">
                <div class="lp-main">
                    <ListToolbar
                        v-model:filter="filter" v-model:search="search" v-model:sort="sort" :tabs="tabs" :sorts="sorts"
                        :placeholder="t('polls.searchPlaceholder')" :shown="filteredPolls.length" :total="polls.length" :loading="loading" refreshable @refresh="loadPolls"
                    />

                    <ListSkeleton v-if="loading && !polls.length" />

                    <div v-else-if="!polls.length" class="pt-card pt-empty">
                        <div class="pt-empty-ico"><q-icon name="bi-ui-checks" /></div>
                        <div class="pt-empty-t">{{ t('polls.emptyTitle') }}</div>
                        <div>{{ t('polls.emptyText') }}</div>
                    </div>

                    <div v-else-if="!filteredPolls.length" class="pt-card pt-empty">
                        <div class="pt-empty-ico"><q-icon name="bi-funnel" /></div>
                        <div class="pt-empty-t">{{ t('list.noMatchTitle') }}</div>
                        <div>{{ t('polls.noMatchText') }}</div>
                        <q-btn flat rounded no-caps color="primary" class="pt-act q-mt-md" icon="bi-x-lg" :label="t('list.clear')" @click="filter = ''; search = ''" />
                    </div>

                    <div v-else class="bc-grid bc-grid--one">
                        <PollCard v-for="p in filteredPolls" :key="p.id" :item="p" @open="openDetail(p.id)" />
                    </div>
                </div>

                <aside class="lp-aside">
                    <SideInfo :title="t('polls.why')" :steps="SIDE_STEPS" icon="bi-people">
                        <i18n-t keypath="polls.sideNote" tag="span">
                            <template #link><router-link :to="`${basePath}/discussion`" class="text-primary">{{ t('polls.joinDiscussion') }}</router-link></template>
                        </i18n-t>
                    </SideInfo>
                    <HelpCard />
                </aside>
            </div>
        </div>

        <!-- Detail — a modal (not a page navigation). Refreshing the list on close (@hide) matters
             because the modal never unmounts, so a vote's updated tally / "voted" badge would
             otherwise only show after a manual page reload. -->
        <q-dialog v-model="detailDialog" persistent class="dialog" @hide="loadPolls">
            <q-card class="tone-survey">
                <q-card-section class="row items-center no-wrap">
                    <div>
                        <div class="text-caption">{{ t('polls.dialogCaption') }}</div>
                        <div class="text-h5 text-uppercase">{{ t('polls.dialogTitle') }}</div>
                    </div>
                    <q-space />
                    <q-btn unelevated round flat icon="bi-x-circle" v-close-popup />
                </q-card-section>
                <q-card-section class="col scroll bg-accent">
                    <PollVote :id="selectedId" hide-back />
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
import { getGuestToken } from 'src/utils/guestToken';
import PollVote from 'src/components/PollVote.vue';
import PageBanner from 'src/components/PageBanner.vue';
import ListToolbar from 'src/components/ListToolbar.vue';
import ListSkeleton from 'src/components/ListSkeleton.vue';
import HelpCard from 'src/components/HelpCard.vue';
import PollIllustration from 'src/components/illustrations/PollIllustration.vue';
import PollCard from 'src/components/PollCard.vue';
import SideInfo from 'src/components/SideInfo.vue';
import { useAuthStore } from 'src/stores/auth-store';

const route = useRoute();
const { t } = useI18n();
const features = useFeaturesStore();
const basePath = computed(() => (route.path.startsWith('/home') ? '/home' : ''));

const loading = ref(false);
const polls = ref([]);

const detailDialog = ref(false);
const selectedId = ref(null);
const openDetail = (id) => {
    selectedId.value = id;
    detailDialog.value = true;
};

const search = ref('');
const filter = ref('');
const sort = ref('latest');
const sorts = computed(() => [
    { value: 'latest', label: t('list.sortLatest') },
    { value: 'closing', label: t('list.sortClosing') },
    { value: 'popular', label: t('polls.sortPopular') },
]);
// closing soonest first: what is still open and has a date, then what has no date, then what is closed
const closingRank = (item) => (state(item) !== 'open' ? Infinity : (item.expiresAt ? new Date(item.expiresAt).getTime() : Number.MAX_SAFE_INTEGER));
const sorted = (list) => {
    if (sort.value === 'closing') return [...list].sort((a, b) => (closingRank(a) > closingRank(b) ? 1 : closingRank(a) < closingRank(b) ? -1 : 0));
    if (sort.value === 'popular') return [...list].sort((a, b) => (b.totalVotes || 0) - (a.totalVotes || 0));
    return list;
};

const AuthStore = useAuthStore();
const authed = computed(() => AuthStore.isAuthenticated);
// signed in, the step about signing in says what matters after it
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => (authed.value && n === 1 ? 'step1Member' : `step${n}`)).map(k => ({ title: t(`polls.${k}Title`), text: t(`polls.${k}Text`) })));
// the filters, each with how many it holds; someone signed in can also see what they have not answered yet
const tabs = computed(() => [
    { value: '', label: t('list.fAll'), count: countOf('') },
    ...(authed.value ? [{ value: 'todo', label: t('card.toAnswer'), count: countOf('todo') }] : []),
    { value: 'open', label: t('list.fOpen'), count: countOf('open') },
    { value: 'closed', label: t('list.fClosed'), count: countOf('closed') },
]);
const inGroup = (p, value) => !value || (value === 'todo' ? state(p) === 'open' && !p.hasVoted : (value === 'open' ? state(p) === 'open' : state(p) !== 'open'));
const countOf = (value) => polls.value.filter(p => inGroup(p, value)).length;
const filteredPolls = computed(() => {
    const term = search.value.trim().toLowerCase();
    return sorted(polls.value.filter(p =>
        inGroup(p, filter.value) &&
        (!term || (p.question || '').toLowerCase().includes(term))
    ));
});

const loadPolls = async ({ quiet = false } = {}) => {
    if (!quiet) loading.value = true;
    try {
        const response = await api.get('/poll', { params: { guestToken: getGuestToken() } });
        polls.value = response.data.data || [];
    } catch (e) {
        console.error(e);
    } finally {
        loading.value = false;
    }
};

onMounted(() => loadPolls());

// a survey opened, closed or answered anywhere shows here without reloading the page
useLiveRefresh(['poll'], () => loadPolls({ quiet: true }));
</script>
