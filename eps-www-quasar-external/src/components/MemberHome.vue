<template>
    <!-- the home page of a signed-in citizen: their feedback, and what is waiting for them -->
    <div class="hm">
        <div class="pt-page">
            <PageHead icon="bi-house" :eyebrow="today" :title="t(`home.${partOfDay}`, { name: firstName })" :subtitle="t('home.subtitle')">
                <q-btn unelevated rounded no-caps color="primary" icon="bi-plus-lg" :label="t('landing.ctaFile')" to="/home/complaint?action=file" />
            </PageHead>

            <div class="hm-side hm-side--row">
                <router-link class="hm-num" to="/home/complaint"><q-icon name="bi-hourglass-split" /><b>{{ inProgress }}</b><small>{{ t('home.inProgress') }}</small></router-link>
                <router-link class="hm-num" to="/home/poll"><q-icon name="bi-pencil-square" /><b>{{ toAnswer.length }}</b><small>{{ t('home.toAnswer') }}</small></router-link>
                <router-link class="hm-num" to="/home/discussion"><q-icon name="bi-chat-left-text" /><b>{{ openDiscussions.length }}</b><small>{{ t('home.openDiscussions') }}</small></router-link>
                <WeatherStrip />
            </div>

            <div class="hm-cols hm-cols--wide hm-section">
                <div>
                    <div class="hm-head">
                        <h2 class="hm-h2">{{ t('home.latest') }}</h2>
                        <router-link class="hm-all" to="/home/complaint">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
                    </div>
                    <div class="hm-stack">
                        <FeedbackRow v-for="c in complaints.slice(0, 3)" :key="c.id" :item="c" @open="router.push(`/home/complaint?open=${c.id}`)" />
                        <div v-if="!complaints.length" class="hm-none">{{ t('home.nothingFiled') }}</div>
                    </div>
                </div>

                <div>
                    <div class="hm-head">
                        <h2 class="hm-h2">{{ t('home.waiting') }}</h2>
                        <router-link class="hm-all" to="/home/poll">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
                    </div>
                    <div class="hm-stack">
                        <PollCard v-for="p in toAnswer.slice(0, 3)" :key="p.id" :item="p" compact @open="router.push(`/home/poll/${p.id}`)" />
                        <div v-if="!toAnswer.length" class="hm-none">{{ t('home.allAnswered') }}</div>
                    </div>

                    <div class="hm-head q-mt-lg">
                        <h2 class="hm-h2">{{ t('home.discussions') }}</h2>
                        <router-link class="hm-all" to="/home/discussion">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
                    </div>
                    <div class="hm-stack">
                        <DiscussionCard v-for="d in openDiscussions.slice(0, 2)" :key="d.id" :item="d" compact @open="router.push(`/home/discussion/${d.id}`)" />
                        <div v-if="!openDiscussions.length" class="hm-none">{{ t('home.noDiscussions') }}</div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</template>

<script setup>
import { computed, ref, onMounted } from 'vue';
import moment from 'moment';
import { useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import { stateOf } from 'src/composables/useBoard';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import PageHead from 'src/components/PageHead.vue';
import FeedbackRow from 'src/components/FeedbackRow.vue';
import DiscussionCard from 'src/components/DiscussionCard.vue';
import PollCard from 'src/components/PollCard.vue';
import WeatherStrip from 'src/components/WeatherStrip.vue';

const router = useRouter();
const { t, locale } = useI18n();
const authStore = useAuthStore();

const firstName = computed(() => authStore.user?.firstname || '');
const today = computed(() => { void locale.value; return moment().format('dddd, MMMM D'); });
const partOfDay = computed(() => { const h = new Date().getHours(); return h < 12 ? 'morning' : (h < 18 ? 'afternoon' : 'evening'); });

const complaints = ref([]);
const discussions = ref([]);
const polls = ref([]);
const inProgress = computed(() => complaints.value.filter(c => ['pending', 'unassigned', 'received', 'ongoing'].includes(c.status)).length);
const openDiscussions = computed(() => discussions.value.filter(d => stateOf(d) === 'open'));
const toAnswer = computed(() => polls.value.filter(p => stateOf(p) === 'open' && !p.hasVoted));

// each block loads on its own: one that fails does not empty the others
const pull = async (target, url) => {
    try {
        const response = await api.get(url);
        target.value = response.data.data || [];
    } catch (e) {
        console.error(e);
    }
};
const loadComplaints = () => pull(complaints, '/citizen/complaints');
const loadDiscussions = () => pull(discussions, '/discussion');
const loadPolls = () => pull(polls, '/poll');

onMounted(() => { loadComplaints(); loadDiscussions(); loadPolls(); });
useLiveRefresh(['complaint'], loadComplaints);
useLiveRefresh(['discussion'], loadDiscussions);
useLiveRefresh(['poll'], loadPolls);
</script>
