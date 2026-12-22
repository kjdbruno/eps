<template>
    <AuthShell>
        <FeatureOff v-if="!features.on('feedback')" :name="t('nav.feedback')" />
        <div v-else class="tone-feedback">
            <SectionHero
                icon="bi-chat-quote" :eyebrow="t('guestFeedback.eyebrow')" :title="t('nav.feedback')"
                :subtitle="t('guestFeedback.subtitle')"
            >
                <router-link class="sh-act sh-act--main" to="/login"><q-icon name="bi-box-arrow-in-right" />{{ t('guestFeedback.signInToFile') }}</router-link>
                <router-link class="sh-act" to="/register"><q-icon name="bi-person-plus" />{{ t('guestFeedback.createAccount') }}</router-link>
            </SectionHero>

            <div class="pt-split">
                <div>
                    <div class="row items-center no-wrap q-mb-md">
                        <div class="col">
                            <div class="pt-title" style="font-size: 20px;">{{ t('guestFeedback.happening') }}</div>
                            <div class="pt-sub">{{ t('guestFeedback.happeningSub') }}</div>
                        </div>
                        <q-btn flat rounded no-caps color="primary" icon="bi-shuffle" :label="t('guestFeedback.showOthers')" :loading="loading" @click="load" />
                    </div>

                    <div v-if="loading && !items.length" class="row justify-center q-py-xl"><q-spinner-oval size="lg" color="primary" /></div>

                    <div v-else-if="!items.length" class="pt-card pt-empty">
                        <div class="pt-empty-ico"><q-icon name="bi-chat-left-text" /></div>
                        <div class="pt-empty-t">{{ t('guestFeedback.noneTitle') }}</div>
                        <div>{{ t('guestFeedback.noneText') }}</div>
                    </div>

                    <div v-else class="pt-rows">
                        <div v-for="(f, i) in items" :key="i" class="sc sc--static">
                            <div class="sc-top">
                                <span class="sc-ico"><q-icon name="bi-chat-quote" /></span>
                                <div class="sc-main">
                                    <div class="sc-type">{{ t('guestFeedback.type') }}</div>
                                    <div class="sc-title">{{ f.offices.length ? f.offices.join(' · ') : t('guestFeedback.cityOffices') }}</div>
                                </div>
                                <span class="pt-pill" :class="`pt-st-${f.status}`">{{ t(`status.${f.status}`, f.status) }}</span>
                            </div>
                            <div class="sc-desc sc-desc--more">{{ f.content }}</div>
                            <div class="sc-foot">
                                <span class="sc-chip"><q-icon name="bi-clock" size="13px" />{{ ago(f.createdAt) }}</span>
                            </div>
                        </div>
                    </div>
                </div>
                <SideInfo :title="t('guestFeedback.sideTitle')" :steps="SIDE_STEPS" icon="bi-incognito">{{ t('guestFeedback.sideNote') }}</SideInfo>
            </div>
        </div>
    </AuthShell>
</template>

<script setup>
import FeatureOff from 'src/components/FeatureOff.vue';
import { useFeaturesStore } from 'src/stores/features-store';
import { ref, computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import moment from 'moment';
import { api } from 'src/boot/axios';
import { useAuthStore } from 'src/stores/auth-store';
import AuthShell from 'src/components/AuthShell.vue';
import SectionHero from 'src/components/SectionHero.vue';
import SideInfo from 'src/components/SideInfo.vue';

const { t, locale } = useI18n();
const features = useFeaturesStore();
const SIDE_STEPS = computed(() => [1, 2, 3].map(n => ({ title: t(`guestFeedback.step${n}Title`), text: t(`guestFeedback.step${n}Text`) })));

const router = useRouter();
const authStore = useAuthStore();

const items = ref([]);
const loading = ref(false);
// reading locale makes the screen redraw the time when the language is switched
const ago = (time) => { void locale.value; return moment(time).fromNow(); };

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
