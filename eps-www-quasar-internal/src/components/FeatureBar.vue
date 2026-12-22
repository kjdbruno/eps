<template>
    <transition name="fb">
        <div v-if="features.off.length && !closed" class="fb" role="status">
            <div class="fb-head">
                <q-icon name="bi-lock-fill" size="14px" />
                <span class="fb-label">Read-only mode</span>
                <q-space />
                <q-btn flat round dense size="sm" icon="bi-x-lg" aria-label="Close this notice" @click="close" />
            </div>

            <div class="fb-body">
                <div class="fb-face"><q-icon name="bi-lock" size="24px" /></div>
                <div class="fb-text">
                    <div class="fb-title">{{ names }}</div>
                    <div v-if="isSuper" class="fb-sub">
                        {{ features.off.length > 1 ? 'are' : 'is' }} switched off: read-only for everybody but you.
                    </div>
                    <div v-else class="fb-sub">
                        {{ features.off.length > 1 ? 'are' : 'is' }} switched off by the Superadmin. You can read {{ features.off.length > 1 ? 'them' : 'it' }},
                        but nothing new can be added or changed until {{ features.off.length > 1 ? 'they are' : 'it is' }} switched on again.
                    </div>
                </div>
                <q-btn
                    v-if="isSuper" unelevated no-caps color="primary" icon-right="bi-arrow-right" label="Features" class="fb-open"
                    @click="open"
                />
            </div>
        </div>
    </transition>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import { useAuthStore } from 'src/stores/auth-store';
import { useFeaturesStore } from 'src/stores/features-store';

// A card at the top of the screen, like the SOS alert, while any part is switched off (Preference > Features). It can be closed
// for the rest of the session, and comes back when the list of what is off changes.
const KEY = 'staff:features-closed';
const authStore = useAuthStore();
const features = useFeaturesStore();
const router = useRouter();
const isSuper = computed(() => authStore.user?.role === 'super');
const names = computed(() => features.off.map(f => f.label).join(', '));
const signature = computed(() => features.off.map(f => f.key).join(','));
const closedFor = ref(sessionStorage.getItem(KEY) || '');
const closed = computed(() => closedFor.value === signature.value);

const close = () => { closedFor.value = signature.value; sessionStorage.setItem(KEY, signature.value); };
const open = () => router.push({ name: 'feature preference' });

onMounted(() => features.start());
onBeforeUnmount(() => features.stop());
</script>

<style scoped>
.fb { position: fixed; z-index: 8900; top: 8px; left: 50%; transform: translateX(-50%); width: min(520px, calc(100vw - 24px)); border-radius: 18px; background: #fff; color: #1D2940; border: 2px solid #B7791F; box-shadow: 0 14px 36px rgba(16, 24, 40, .22); overflow: hidden; }
.fb-head { display: flex; align-items: center; gap: 8px; min-height: 36px; padding: 3px 8px 3px 14px; background: #B7791F; color: #fff; }
.fb-label { font-size: 12px; font-weight: 800; letter-spacing: .12em; text-transform: uppercase; }
.fb-body { display: flex; align-items: center; gap: 12px; padding: 12px 12px 12px 14px; }
.fb-face { flex: none; width: 46px; height: 46px; border-radius: 14px; display: grid; place-items: center; background: #FFF6E0; color: #B7791F; }
.fb-text { flex: 1 1 auto; min-width: 0; }
.fb-title { font-size: 15px; font-weight: 800; line-height: 1.3; overflow-wrap: anywhere; }
.fb-sub { margin-top: 3px; font-size: 12.5px; line-height: 1.4; color: #6B7A99; }
.fb-open { flex: none; border-radius: 12px; font-weight: 800; padding: 0 16px; min-height: 40px; }
.fb-enter-active, .fb-leave-active { transition: opacity .2s, margin-top .2s; }
.fb-enter-from, .fb-leave-to { opacity: 0; margin-top: -20px; }
</style>
