<template>
    <!-- the home page, for a visitor and for a signed-in citizen alike: one website, with their own things added -->
    <div class="hm">
        <section class="hm-hero">
            <div class="hm-wrap hm-hero-grid">
                <div>
                    <span class="hm-badge">{{ member ? t(`home.${partOfDay}`, { name: firstName }) : t('landing.openToAll') }}</span>
                    <h1 class="hm-h1">{{ t('landing.h1a') }}<br />{{ t('landing.h1b') }} <em>{{ t('landing.h1c') }}</em></h1>
                    <p class="hm-lead">{{ t('landing.lead') }}</p>
                    <div class="hm-cta">
                        <q-btn unelevated rounded no-caps color="primary" class="pt-act hm-main" icon="bi-plus-lg" :label="t('landing.ctaFile')" :to="links.file" />
                        <q-btn flat rounded no-caps color="primary" class="pt-act" :icon="member ? 'bi-card-list' : 'bi-box-arrow-in-right'" :label="member ? t('home.mine') : t('nav.signIn')" :to="member ? '/home/complaint' : '/login'" />
                    </div>
                    <WeatherStrip />
                </div>
                <CityIllustration class="hm-art" />
            </div>
        </section>

        <section class="hm-band">
            <div class="hm-wrap">
                <header class="hm-title"><h2>{{ t('home.services') }}</h2><p>{{ t('home.servicesSub') }}</p></header>
                <div class="hm-ways">
                    <router-link v-for="w in ways" :key="w.title" class="hm-way" :to="w.to">
                        <span class="hm-way-art"><component :is="w.art" /></span>
                        <span class="hm-way-body"><b>{{ w.title }}</b><small>{{ w.text }}</small><em>{{ w.cta }} <q-icon name="bi-arrow-right" /></em></span>
                    </router-link>
                </div>
            </div>
        </section>

        <section v-if="member" class="hm-band">
            <div class="hm-wrap">
                <header class="hm-title"><h2>{{ t('home.latest') }}</h2><p>{{ t('home.latestSub') }}</p></header>
                <div v-if="complaints.length" class="bc-grid" :class="{ 'hm-solo': complaints.length === 1 }">
                    <FeedbackRow v-for="c in complaints.slice(0, 2)" :key="c.id" :item="c" @open="router.push(`/home/complaint?open=${c.id}`)" />
                </div>
                <div v-else class="hm-none">{{ t('home.nothingFiled') }}</div>
                <div class="hm-more"><q-btn flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('home.seeAll')" to="/home/complaint" /></div>
            </div>
        </section>

        <section class="hm-band">
            <div class="hm-wrap">
                <header class="hm-title"><h2>{{ t('home.haveSay') }}</h2><p>{{ t('home.haveSaySub') }}</p></header>
                <div class="hm-cols">
                    <div>
                        <div class="hm-head">
                            <h3 class="hm-h3">{{ t('home.discussions') }} <span class="hm-count">{{ openDiscussions.length }}</span></h3>
                            <q-btn flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('home.seeAll')" :to="links.discussions" />
                        </div>
                        <div class="hm-stack">
                            <DiscussionCard v-for="d in openDiscussions.slice(0, 3)" :key="d.id" :item="d" compact @open="router.push(`${links.discussions}/${d.id}`)" />
                            <div v-if="!openDiscussions.length" class="hm-none">{{ t('home.noDiscussions') }}</div>
                        </div>
                    </div>
                    <div>
                        <div class="hm-head">
                            <h3 class="hm-h3">{{ t('home.surveys') }} <span class="hm-count">{{ openPolls.length }}</span></h3>
                            <q-btn flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('home.seeAll')" :to="links.polls" />
                        </div>
                        <div class="hm-stack">
                            <PollCard v-for="p in openPolls.slice(0, 3)" :key="p.id" :item="p" compact @open="router.push(`${links.polls}/${p.id}`)" />
                            <div v-if="!openPolls.length" class="hm-none">{{ t('home.noSurveys') }}</div>
                        </div>
                    </div>
                </div>
            </div>
        </section>

        <section v-if="feed.length" class="hm-band">
            <div class="hm-wrap">
                <header class="hm-title"><h2>{{ t('home.reporting') }}</h2><p>{{ t('home.reportingSub') }}</p></header>
                <div class="hm-feed">
                    <FeedCard v-for="(f, i) in feed" :key="i" :item="f" />
                </div>
                <div v-if="!member" class="hm-more"><q-btn flat rounded no-caps color="primary" class="pt-more" icon-right="bi-arrow-right" :label="t('home.seeAll')" to="/file-complaint" /></div>
            </div>
        </section>

        <section class="hm-band">
            <div class="hm-wrap">
                <header class="hm-title"><h2>{{ t('landing.howTitle') }}</h2></header>
                <ol class="hm-steps">
                    <li v-for="(s, i) in steps" :key="s.title"><span>{{ i + 1 }}</span><b>{{ s.title }}</b><small>{{ s.text }}</small></li>
                </ol>
            </div>
        </section>

        <section class="hm-band">
            <div class="hm-wrap hm-wrap--narrow">
                <header class="hm-title"><h2>{{ t('landing.faqTitle') }}</h2></header>
                <q-list class="hm-faq">
                    <q-expansion-item v-for="q in faq" :key="q.q" :label="q.q" header-class="hm-faq-h" expand-icon="bi-chevron-down" expanded-icon="bi-chevron-up">
                        <div class="hm-faq-a">{{ q.a }}</div>
                    </q-expansion-item>
                </q-list>
            </div>
        </section>

        <section class="hm-band">
            <div class="hm-wrap">
                <div class="hm-help">
                    <div>
                        <h2>{{ t('landing.needHand') }}</h2>
                        <p>{{ t('landing.writeUs', { email: 'cicto@sanfernandocity.gov.ph' }) }}</p>
                    </div>
                    <q-btn unelevated rounded no-caps color="primary" class="pt-act hm-main" icon="bi-plus-lg" :label="t('landing.ctaFile')" :to="links.file" />
                </div>
            </div>
        </section>
    </div>
</template>

<script setup>
import { computed, ref, onMounted } from 'vue';
import { useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import { getGuestToken } from 'src/utils/guestToken';
import { stateOf } from 'src/composables/useBoard';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import DiscussionCard from 'src/components/DiscussionCard.vue';
import PollCard from 'src/components/PollCard.vue';
import FeedCard from 'src/components/FeedCard.vue';
import FeedbackRow from 'src/components/FeedbackRow.vue';
import WeatherStrip from 'src/components/WeatherStrip.vue';
import CityIllustration from 'src/components/illustrations/CityIllustration.vue';
import ComplaintIllustration from 'src/components/illustrations/ComplaintIllustration.vue';
import DiscussionIllustration from 'src/components/illustrations/DiscussionIllustration.vue';
import PollIllustration from 'src/components/illustrations/PollIllustration.vue';

// true on /home, where the visitor is signed in
const props = defineProps({ member: { type: Boolean, default: false } });

const router = useRouter();
const { t } = useI18n();
const authStore = useAuthStore();

const firstName = computed(() => authStore.user?.firstname || '');
const partOfDay = computed(() => { const h = new Date().getHours(); return h < 12 ? 'morning' : (h < 18 ? 'afternoon' : 'evening'); });
const links = computed(() => props.member
    ? { file: '/home/complaint?action=file', feedback: '/home/complaint', discussions: '/home/discussion', polls: '/home/poll' }
    : { file: '/file-complaint', feedback: '/file-complaint', discussions: '/discussion', polls: '/poll' });

const complaints = ref([]);
const discussions = ref([]);
const polls = ref([]);
const feed = ref([]);
const openDiscussions = computed(() => discussions.value.filter(d => stateOf(d) === 'open'));
const openPolls = computed(() => polls.value.filter(p => stateOf(p) === 'open'));

// each block loads on its own: one that fails does not empty the others
const pull = async (target, url, params) => {
    try {
        const response = await api.get(url, { params });
        target.value = response.data.data || [];
    } catch (e) {
        console.error(e);
    }
};
const loadComplaints = () => (props.member ? pull(complaints, '/citizen/complaints') : null);
const loadDiscussions = () => pull(discussions, '/discussion');
const loadPolls = () => pull(polls, '/poll', props.member ? undefined : { guestToken: getGuestToken() });

onMounted(() => {
    loadComplaints();
    loadDiscussions();
    loadPolls();
    pull(feed, '/complaint/public/feed', { limit: 4 });
});
useLiveRefresh(['complaint'], loadComplaints);
useLiveRefresh(['discussion'], loadDiscussions);
useLiveRefresh(['poll'], loadPolls);

const ways = computed(() => [
    { title: t('nav.feedback'), art: ComplaintIllustration, to: links.value.feedback, text: t('landing.svcFeedbackText'), cta: t('landing.ctaFile') },
    { title: t('nav.discussion'), art: DiscussionIllustration, to: links.value.discussions, text: t(props.member ? 'home.svcDiscussionText' : 'landing.svcDiscussionText'), cta: t('landing.ctaDiscussion') },
    { title: t('nav.survey'), art: PollIllustration, to: links.value.polls, text: t(props.member ? 'home.svcPollText' : 'landing.svcPollText'), cta: t('landing.ctaPoll') },
]);
const steps = computed(() => [1, 2, 3, 4].map(n => ({ title: t(`landing.step${n}Title`), text: t(n === 1 && props.member ? 'home.step1Text' : `landing.step${n}Text`) })));
const faq = computed(() => [1, 2, 3, 4].map(n => ({ q: t(`landing.q${n}`), a: t(`landing.a${n}`) })));
</script>
