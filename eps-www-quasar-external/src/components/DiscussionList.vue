<template>
    <FeatureOff v-if="!features.on('discussion')" :name="t('nav.discussion')" />
    <div v-else class="tone-discussion">
        <SectionHero
            icon="bi-people" :eyebrow="authed ? t('discussions.eyebrow') : t('list.openEyebrowGuest')" :title="t('discussions.title')"
            :subtitle="authed ? t('discussions.subtitle') : t('discussions.subtitleGuest')"
            :stats="authed ? stats : []"
        >
            <template v-if="authed">
                <button type="button" class="sh-act sh-act--main" @click="showOpen"><q-icon name="bi-chat-dots" />{{ t('discussions.joinOpen') }}</button>
                <router-link class="sh-act" to="/home/complaint?action=file"><q-icon name="bi-plus-lg" />{{ t('nav.fileFeedback') }}</router-link>
            </template>
            <template v-else>
                <router-link class="sh-act sh-act--main" to="/login"><q-icon name="bi-box-arrow-in-right" />{{ t('discussions.signInJoin') }}</router-link>
                <router-link class="sh-act" to="/register"><q-icon name="bi-person-plus" />{{ t('list.createAccount') }}</router-link>
            </template>
        </SectionHero>

        <!-- signed out: the list with the short "how it works" beside it, the same as the Feedback page -->
        <div :class="{ 'pt-split': isPublic }">
        <div>
            <div class="row items-center no-wrap q-mb-md">
                <div class="col">
                    <div class="pt-title" style="font-size: 20px;">{{ t('discussions.openTitle') }}</div>
                    <div class="pt-sub">{{ t('discussions.openSub') }}</div>
                </div>
                <q-btn flat rounded no-caps color="primary" icon="bi-arrow-clockwise" :label="t('list.refresh')" :loading="loading" @click="loadDiscussions" />
            </div>

        <q-input ref="searchBox" outlined dense rounded v-model="search" :placeholder="t('discussions.searchPlaceholder')" class="pt-search q-mb-sm">
            <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
        </q-input>
        <div class="pt-chips q-mb-md">
            <button v-for="f in FILTERS" :key="f.value" type="button" class="pt-chip" :class="{ 'pt-chip--on': filter === f.value }" @click="filter = f.value">
                {{ f.label }} &middot; {{ countOf(f.value) }}
            </button>
        </div>

        <div v-if="loading && !discussions.length" class="row justify-center q-py-xl"><q-spinner-oval size="lg" color="primary" /></div>

        <div v-else-if="!discussions.length" class="pt-card pt-empty">
            <div class="pt-empty-ico"><q-icon name="bi-chat-left-text" /></div>
            <div class="pt-empty-t">{{ t('discussions.emptyTitle') }}</div>
            <div>{{ t('discussions.emptyText') }}</div>
        </div>

        <div v-else-if="!filteredDiscussions.length" class="pt-card pt-empty">
            <div class="pt-empty-ico"><q-icon name="bi-funnel" /></div>
            <div class="pt-empty-t">{{ t('list.noMatchTitle') }}</div>
            <div>{{ t('discussions.noMatchText') }}</div>
        </div>

        <div v-else class="pt-rows">
            <div v-for="d in filteredDiscussions" :key="d.id" class="sc" :class="{ 'sc--closed': state(d) !== 'open' }" @click="openDetail(d.id)">
                <div class="sc-top">
                    <span class="sc-ico"><q-icon name="bi-people" /></span>
                    <div class="sc-main">
                        <div class="sc-type">{{ t('discussions.type') }}</div>
                        <div class="sc-title">{{ d.title }}</div>
                    </div>
                    <span class="pt-pill" :class="`pt-st-${state(d)}`">{{ statusLabel(state(d)) }}</span>
                </div>
                <div class="sc-desc" v-if="d.description">{{ d.description }}</div>
                <div class="sc-foot">
                    <span class="sc-chip"><q-icon name="bi-chat-left-text" size="13px" />{{ t('discussions.comments', { n: d.commentCount || 0 }, d.commentCount || 0) }}</span>
                    <span class="sc-go">{{ state(d) === 'open' ? t('discussions.joinIn') : t('discussions.read') }} <q-icon name="bi-arrow-right" /></span>
                </div>
            </div>
        </div>

        </div>
        <SideInfo v-if="isPublic" :title="t('discussions.why')" :steps="SIDE_STEPS" icon="bi-file-earmark-text">
            <i18n-t keypath="discussions.sideNote" tag="span">
                <template #link><router-link :to="isPublic ? '/file-complaint' : '/home/complaint?action=file'" class="text-primary">{{ t('nav.fileFeedback') }}</router-link></template>
            </i18n-t>
        </SideInfo>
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
import FeatureOff from 'src/components/FeatureOff.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { statusLabel } from 'src/i18n';
import { api } from 'src/boot/axios';
import DiscussionThread from 'src/components/DiscussionThread.vue';
import SectionHero from 'src/components/SectionHero.vue';
import SideInfo from 'src/components/SideInfo.vue';
import { useAuthStore } from 'src/stores/auth-store';

const route = useRoute();
const { t } = useI18n();
const features = useFeaturesStore();
const basePath = computed(() => (route.path.startsWith('/home') ? '/home' : ''));
// outside the signed-in layout, the list sits beside a short "how it works"
const isPublic = computed(() => basePath.value !== '/home');
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`discussions.step${n}Title`), text: t(`discussions.step${n}Text`) })));

const detailDialog = ref(false);
const selectedId = ref(null);
const openDetail = (id) => {
    selectedId.value = id;
    detailDialog.value = true;
};

const loading = ref(false);
const discussions = ref([]);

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
// "Join an open discussion": show only the open ones and bring the list into view
const showOpen = () => {
    filter.value = 'open';
    searchBox.value?.$el?.scrollIntoView({ behavior: 'smooth', block: 'center' });
};
// the numbers in the band
const stats = computed(() => [
    { value: discussions.value.length, label: t('discussions.statTopics') },
    { value: discussions.value.filter(d => state(d) === 'open').length, label: t('discussions.statOpen') },
    { value: discussions.value.reduce((n, d) => n + (d.commentCount || 0), 0), label: t('discussions.statComments') },
]);
// "open" on the server but past its end date is expired: it is shown as such everywhere, and counts
// as closed (it takes no comments), the same as in its own window
const state = (d) => (d.status === 'open' && d.isExpired ? 'expired' : d.status);
const inGroup = (d, value) => !value || (value === 'open' ? state(d) === 'open' : state(d) !== 'open');
const countOf = (value) => discussions.value.filter(d => inGroup(d, value)).length;
const filteredDiscussions = computed(() => {
    const term = search.value.trim().toLowerCase();
    return discussions.value.filter(d =>
        inGroup(d, filter.value) &&
        (!term || (d.title || '').toLowerCase().includes(term) || (d.description || '').toLowerCase().includes(term))
    );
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
