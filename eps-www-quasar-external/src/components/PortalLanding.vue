<template>
    <!-- the home page of a visitor: what you can do, and what is happening right now -->
    <div class="hm">
        <section class="hm-hero">
            <div class="hm-wrap hm-hero-grid">
                <div>
                    <span class="hm-badge">{{ t('landing.openToAll') }}</span>
                    <h1 class="hm-h1">{{ t('landing.h1a') }}<br />{{ t('landing.h1b') }} <em>{{ t('landing.h1c') }}</em></h1>
                    <p class="hm-lead">{{ t('landing.lead') }}</p>
                    <div class="hm-cta">
                        <q-btn unelevated rounded no-caps color="primary" icon="bi-plus-lg" :label="t('landing.ctaFile')" to="/file-complaint" />
                        <q-btn flat rounded no-caps color="primary" class="ph-quiet" icon="bi-box-arrow-in-right" :label="t('nav.signIn')" to="/login" />
                    </div>
                </div>

                <div class="hm-side">
                    <router-link class="hm-num" to="/discussion"><q-icon name="bi-chat-left-text" /><b>{{ openDiscussions.length }}</b><small>{{ t('home.openDiscussions') }}</small></router-link>
                    <router-link class="hm-num" to="/poll"><q-icon name="bi-ui-checks" /><b>{{ openPolls.length }}</b><small>{{ t('home.openSurveys') }}</small></router-link>
                    <WeatherStrip />
                </div>
            </div>
        </section>

        <section class="hm-wrap hm-section">
            <div class="hm-ways">
                <router-link v-for="w in ways" :key="w.title" class="hm-way" :to="w.to">
                    <span><q-icon :name="w.icon" /></span>
                    <div><b>{{ w.title }}</b><small>{{ w.text }}</small><em>{{ w.cta }} <q-icon name="bi-arrow-right" /></em></div>
                </router-link>
            </div>
        </section>

        <section class="hm-wrap hm-section">
            <div class="hm-cols">
                <div>
                    <div class="hm-head">
                        <h2 class="hm-h2">{{ t('home.discussions') }}</h2>
                        <router-link class="hm-all" to="/discussion">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
                    </div>
                    <div class="hm-stack">
                        <DiscussionCard v-for="d in openDiscussions.slice(0, 3)" :key="d.id" :item="d" compact @open="router.push(`/discussion/${d.id}`)" />
                        <div v-if="!openDiscussions.length" class="hm-none">{{ t('home.noDiscussions') }}</div>
                    </div>
                </div>
                <div>
                    <div class="hm-head">
                        <h2 class="hm-h2">{{ t('home.surveys') }}</h2>
                        <router-link class="hm-all" to="/poll">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
                    </div>
                    <div class="hm-stack">
                        <PollCard v-for="p in openPolls.slice(0, 3)" :key="p.id" :item="p" compact @open="router.push(`/poll/${p.id}`)" />
                        <div v-if="!openPolls.length" class="hm-none">{{ t('home.noSurveys') }}</div>
                    </div>
                </div>
            </div>
        </section>

        <section v-if="feed.length" class="hm-wrap hm-section">
            <div class="hm-head">
                <div>
                    <h2 class="hm-h2">{{ t('home.reporting') }}</h2>
                    <p>{{ t('home.reportingSub') }}</p>
                </div>
                <router-link class="hm-all" to="/file-complaint">{{ t('home.seeAll') }} <q-icon name="bi-arrow-right" /></router-link>
            </div>
            <div class="bc-grid">
                <FeedCard v-for="(f, i) in feed" :key="i" :item="f" />
            </div>
        </section>

        <section class="hm-wrap hm-section">
            <div class="hm-head"><h2 class="hm-h2">{{ t('landing.howTitle') }}</h2></div>
            <ol class="hm-steps">
                <li v-for="(s, i) in steps" :key="s.title"><span>{{ i + 1 }}</span><b>{{ s.title }}</b><small>{{ s.text }}</small></li>
            </ol>
        </section>

        <section class="hm-wrap hm-section">
            <div class="hm-cols hm-cols--wide">
                <div>
                    <div class="hm-head"><h2 class="hm-h2">{{ t('landing.faqTitle') }}</h2></div>
                    <q-list class="hm-faq">
                        <q-expansion-item v-for="q in faq" :key="q.q" :label="q.q" header-class="hm-faq-h" expand-icon="bi-chevron-down" expanded-icon="bi-chevron-up">
                            <div class="hm-faq-a">{{ q.a }}</div>
                        </q-expansion-item>
                    </q-list>
                </div>
                <div>
                    <div class="hm-head"><h2 class="hm-h2">{{ t('landing.needHand') }}</h2></div>
                    <div class="hm-help">
                        <q-icon name="bi-envelope" />
                        <div><small>{{ t('landing.writeUs', { email: 'cicto@sanfernandocity.gov.ph' }) }}</small></div>
                    </div>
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
import { getGuestToken } from 'src/utils/guestToken';
import { stateOf } from 'src/composables/useBoard';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import DiscussionCard from 'src/components/DiscussionCard.vue';
import PollCard from 'src/components/PollCard.vue';
import FeedCard from 'src/components/FeedCard.vue';
import WeatherStrip from 'src/components/WeatherStrip.vue';

const router = useRouter();
const { t } = useI18n();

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
const loadDiscussions = () => pull(discussions, '/discussion');
const loadPolls = () => pull(polls, '/poll', { guestToken: getGuestToken() });

onMounted(() => {
    loadDiscussions();
    loadPolls();
    pull(feed, '/complaint/public/feed', { limit: 4 });
});
useLiveRefresh(['discussion'], loadDiscussions);
useLiveRefresh(['poll'], loadPolls);

const ways = computed(() => [
    { title: t('nav.feedback'), icon: 'bi-chat-quote', to: '/file-complaint', text: t('landing.svcFeedbackText'), cta: t('landing.ctaFile') },
    { title: t('nav.discussion'), icon: 'bi-people', to: '/discussion', text: t('landing.svcDiscussionText'), cta: t('landing.ctaDiscussion') },
    { title: t('nav.survey'), icon: 'bi-ui-checks', to: '/poll', text: t('landing.svcPollText'), cta: t('landing.ctaPoll') },
]);
const steps = computed(() => [1, 2, 3, 4].map(n => ({ title: t(`landing.step${n}Title`), text: t(`landing.step${n}Text`) })));
const faq = computed(() => [1, 2, 3, 4].map(n => ({ q: t(`landing.q${n}`), a: t(`landing.a${n}`) })));
</script>
