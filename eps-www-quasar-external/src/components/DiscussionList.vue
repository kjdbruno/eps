<template>
    <div class="tone-discussion">
        <FeatureBanner feature="discussion" :name="t('nav.discussion')" />
        <PageHead
            icon="bi-people" :eyebrow="authed ? t('discussions.eyebrow') : t('list.openEyebrowGuest')" :title="t('discussions.title')"
            :subtitle="authed ? t('discussions.subtitle') : t('discussions.subtitleGuest')"
        >
            <template v-if="!authed">
                <q-btn unelevated rounded no-caps color="primary" icon="bi-box-arrow-in-right" :label="t('discussions.signInJoin')" to="/login" />
                <q-btn flat rounded no-caps color="primary" class="ph-quiet" icon="bi-person-plus" :label="t('list.createAccount')" to="/register" />
            </template>
        </PageHead>

        <StatTabs v-model="filter" :tabs="tabs" />

        <!-- signed out: the list with the short "how it works" beside it, the same as the Feedback page -->
        <div :class="{ 'pt-split': isPublic }">
            <div>
                <div class="tb">
                    <q-input outlined dense rounded v-model="search" :placeholder="t('discussions.searchPlaceholder')" class="pt-search">
                        <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
                    </q-input>
                    <q-btn flat round color="primary" icon="bi-arrow-clockwise" :aria-label="t('list.refresh')" :loading="loading" @click="loadDiscussions">
                        <q-tooltip>{{ t('list.refresh') }}</q-tooltip>
                    </q-btn>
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

                <div v-else class="bc-grid" :class="{ 'bc-grid--one': isPublic }">
                    <DiscussionCard v-for="d in filteredDiscussions" :key="d.id" :item="d" @open="openDetail(d.id)" />
                </div>
            </div>
            <SideInfo v-if="isPublic" :title="t('discussions.why')" :steps="SIDE_STEPS" icon="bi-file-earmark-text">
                <i18n-t keypath="discussions.sideNote" tag="span">
                    <template #link><router-link to="/file-complaint" class="text-primary">{{ t('nav.fileFeedback') }}</router-link></template>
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
import FeatureBanner from 'src/components/FeatureBanner.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { stateOf as state } from 'src/composables/useBoard';
import { api } from 'src/boot/axios';
import DiscussionThread from 'src/components/DiscussionThread.vue';
import PageHead from 'src/components/PageHead.vue';
import StatTabs from 'src/components/StatTabs.vue';
import DiscussionCard from 'src/components/DiscussionCard.vue';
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
const filter = ref('');

const AuthStore = useAuthStore();
const authed = computed(() => AuthStore.isAuthenticated);
// the counts at the top, which are also the filters
const tabs = computed(() => [
    { value: '', label: t('list.fAll'), icon: 'bi-collection', count: countOf('') },
    { value: 'open', label: t('list.fOpen'), icon: 'bi-unlock', count: countOf('open') },
    { value: 'closed', label: t('list.fClosed'), icon: 'bi-lock', count: countOf('closed') },
]);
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
