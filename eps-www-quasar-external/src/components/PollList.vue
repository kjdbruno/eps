<template>
    <FeatureOff v-if="!features.on('survey')" :name="t('nav.survey')" />
    <div v-else class="tone-survey">
        <SectionHero
            icon="bi-ui-checks" :eyebrow="authed ? t('polls.eyebrow') : t('list.openEyebrowGuest')" :title="t('polls.title')"
            :subtitle="authed ? t('polls.subtitle') : t('polls.subtitleGuest')"
            :stats="authed ? stats : []"
        >
            <template v-if="authed">
                <button type="button" class="sh-act sh-act--main" @click="showOpen"><q-icon name="bi-check2-square" />{{ t('polls.answerOpen') }}</button>
                <router-link class="sh-act" to="/home/complaint?action=file"><q-icon name="bi-plus-lg" />{{ t('nav.fileFeedback') }}</router-link>
            </template>
            <template v-else>
                <router-link class="sh-act sh-act--main" to="/login"><q-icon name="bi-box-arrow-in-right" />{{ t('polls.signInAnswer') }}</router-link>
                <router-link class="sh-act" to="/register"><q-icon name="bi-person-plus" />{{ t('list.createAccount') }}</router-link>
            </template>
        </SectionHero>

        <!-- signed out: the list with the short "how it works" beside it, the same as the Feedback page -->
        <div :class="{ 'pt-split': isPublic }">
        <div>
            <div class="row items-center no-wrap q-mb-md">
                <div class="col">
                    <div class="pt-title" style="font-size: 20px;">{{ t('polls.openTitle') }}</div>
                    <div class="pt-sub">{{ t('polls.openSub') }}</div>
                </div>
                <q-btn flat rounded no-caps color="primary" icon="bi-arrow-clockwise" :label="t('list.refresh')" :loading="loading" @click="loadPolls" />
            </div>

        <q-input ref="searchBox" outlined dense rounded v-model="search" :placeholder="t('polls.searchPlaceholder')" class="pt-search q-mb-sm">
            <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
        </q-input>
        <div class="pt-chips q-mb-md">
            <button v-for="f in FILTERS" :key="f.value" type="button" class="pt-chip" :class="{ 'pt-chip--on': filter === f.value }" @click="filter = f.value">
                {{ f.label }} &middot; {{ countOf(f.value) }}
            </button>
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

        <div v-else class="pt-rows">
            <div v-for="p in filteredPolls" :key="p.id" class="sc" :class="{ 'sc--closed': state(p) !== 'open' }" @click="openDetail(p.id)">
                <div class="sc-top">
                    <span class="sc-ico"><q-icon name="bi-ui-checks" /></span>
                    <div class="sc-main">
                        <div class="sc-type">{{ t('polls.type') }}</div>
                        <div class="sc-title">{{ p.question }}</div>
                    </div>
                    <span class="pt-pill" :class="`pt-st-${state(p)}`">{{ statusLabel(state(p)) }}</span>
                </div>
                <div class="sc-foot">
                    <span class="sc-chips">
                        <span class="sc-chip"><q-icon name="bi-ui-checks" size="13px" />{{ t('polls.questions', { n: p.questionCount || 1 }, p.questionCount || 1) }}</span>
                        <span class="sc-chip"><q-icon name="bi-people" size="13px" />{{ t('polls.responses', { n: p.totalVotes || 0 }, p.totalVotes || 0) }}</span>
                        <span v-if="p.hasVoted" class="sc-chip"><q-icon name="bi-check-circle-fill" size="13px" />{{ t('polls.youAnswered') }}</span>
                    </span>
                    <span class="sc-go">{{ p.hasVoted || state(p) !== 'open' ? t('polls.seeResults') : t('polls.answer') }} <q-icon name="bi-arrow-right" /></span>
                </div>
            </div>
        </div>

        </div>
        <SideInfo v-if="isPublic" :title="t('polls.why')" :steps="SIDE_STEPS" icon="bi-people">
            <i18n-t keypath="polls.sideNote" tag="span">
                <template #link><router-link :to="isPublic ? '/discussion' : '/home/discussion'" class="text-primary">{{ t('polls.joinDiscussion') }}</router-link></template>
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
import FeatureOff from 'src/components/FeatureOff.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { statusLabel } from 'src/i18n';
import { api } from 'src/boot/axios';
import { getGuestToken } from 'src/utils/guestToken';
import PollVote from 'src/components/PollVote.vue';
import SectionHero from 'src/components/SectionHero.vue';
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
const FILTERS = computed(() => [
    { label: t('list.fAll'), value: '' },
    { label: t('list.fOpen'), value: 'open' },
    { label: t('list.fClosed'), value: 'closed' },
]);
const filter = ref('');

const AuthStore = useAuthStore();
const authed = computed(() => AuthStore.isAuthenticated);
const searchBox = ref(null);
// "Vote on an open poll": show only the open ones and bring the list into view
const showOpen = () => {
    filter.value = 'open';
    searchBox.value?.$el?.scrollIntoView({ behavior: 'smooth', block: 'center' });
};
// the numbers in the band
const stats = computed(() => [
    { value: polls.value.length, label: t('polls.statSurveys') },
    { value: polls.value.filter(p => state(p) === 'open').length, label: t('polls.statOpen') },
    { value: polls.value.reduce((n, p) => n + (p.totalVotes || 0), 0), label: t('polls.statResponses') },
]);
// "open" on the server but past its end date is expired: it is shown as such everywhere, and counts
// as closed (it takes no votes), the same as in its own window
const state = (p) => (p.status === 'open' && p.isExpired ? 'expired' : p.status);
const inGroup = (p, value) => !value || (value === 'open' ? state(p) === 'open' : state(p) !== 'open');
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
