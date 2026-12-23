<template>
    <div class="tone-survey">
        <FeatureBanner feature="survey" :name="t('nav.survey')" />
        <PageHead
            icon="bi-ui-checks" :eyebrow="authed ? t('polls.eyebrow') : t('list.openEyebrowGuest')" :title="t('polls.title')"
            :subtitle="authed ? t('polls.subtitle') : t('polls.subtitleGuest')"
        >
            <template v-if="!authed">
                <q-btn unelevated rounded no-caps color="primary" icon="bi-box-arrow-in-right" :label="t('polls.signInAnswer')" to="/login" />
                <q-btn flat rounded no-caps color="primary" class="ph-quiet" icon="bi-person-plus" :label="t('list.createAccount')" to="/register" />
            </template>
        </PageHead>

        <StatTabs v-model="filter" :tabs="tabs" />

        <!-- signed out: the list with the short "how it works" beside it, the same as the Feedback page -->
        <div :class="{ 'pt-split': isPublic }">
            <div>
                <div class="tb">
                    <q-input outlined dense rounded v-model="search" :placeholder="t('polls.searchPlaceholder')" class="pt-search">
                        <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
                    </q-input>
                    <q-btn flat round color="primary" icon="bi-arrow-clockwise" :aria-label="t('list.refresh')" :loading="loading" @click="loadPolls">
                        <q-tooltip>{{ t('list.refresh') }}</q-tooltip>
                    </q-btn>
                </div>

                <div v-if="loading && !polls.length" class="row justify-center q-py-xl"><q-spinner-oval size="lg" color="primary" /></div>

                <div v-else-if="!polls.length" class="pt-card pt-empty">
                    <div class="pt-empty-ico"><q-icon name="bi-ui-checks" /></div>
                    <div class="pt-empty-t">{{ t('polls.emptyTitle') }}</div>
                    <div>{{ t('polls.emptyText') }}</div>
                </div>

                <div v-else-if="!filteredPolls.length" class="pt-card pt-empty">
                    <div class="pt-empty-ico"><q-icon name="bi-funnel" /></div>
                    <div class="pt-empty-t">{{ t('list.noMatchTitle') }}</div>
                    <div>{{ t('polls.noMatchText') }}</div>
                </div>

                <div v-else class="bc-grid" :class="{ 'bc-grid--one': isPublic }">
                    <PollCard v-for="p in filteredPolls" :key="p.id" :item="p" @open="openDetail(p.id)" />
                </div>
            </div>
            <SideInfo v-if="isPublic" :title="t('polls.why')" :steps="SIDE_STEPS" icon="bi-people">
                <i18n-t keypath="polls.sideNote" tag="span">
                    <template #link><router-link to="/discussion" class="text-primary">{{ t('polls.joinDiscussion') }}</router-link></template>
                </i18n-t>
            </SideInfo>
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
import PageHead from 'src/components/PageHead.vue';
import StatTabs from 'src/components/StatTabs.vue';
import PollCard from 'src/components/PollCard.vue';
import SideInfo from 'src/components/SideInfo.vue';
import { useAuthStore } from 'src/stores/auth-store';

const route = useRoute();
const { t } = useI18n();
const features = useFeaturesStore();
const basePath = computed(() => (route.path.startsWith('/home') ? '/home' : ''));
// outside the signed-in layout, the list sits beside a short "how it works"
const isPublic = computed(() => basePath.value !== '/home');
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`polls.step${n}Title`), text: t(`polls.step${n}Text`) })));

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

const AuthStore = useAuthStore();
const authed = computed(() => AuthStore.isAuthenticated);
// the counts at the top, which are also the filters; someone signed in can also see what they have not answered yet
const tabs = computed(() => [
    { value: '', label: t('list.fAll'), icon: 'bi-collection', count: countOf('') },
    ...(authed.value ? [{ value: 'todo', label: t('card.toAnswer'), icon: 'bi-pencil-square', count: countOf('todo') }] : []),
    { value: 'open', label: t('list.fOpen'), icon: 'bi-unlock', count: countOf('open') },
    { value: 'closed', label: t('list.fClosed'), icon: 'bi-lock', count: countOf('closed') },
]);
const inGroup = (p, value) => !value || (value === 'todo' ? state(p) === 'open' && !p.hasVoted : (value === 'open' ? state(p) === 'open' : state(p) !== 'open'));
const countOf = (value) => polls.value.filter(p => inGroup(p, value)).length;
const filteredPolls = computed(() => {
    const term = search.value.trim().toLowerCase();
    return polls.value.filter(p =>
        inGroup(p, filter.value) &&
        (!term || (p.question || '').toLowerCase().includes(term))
    );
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
