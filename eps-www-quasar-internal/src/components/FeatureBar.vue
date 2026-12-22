<template>
    <div v-if="features.off.length" class="fbar" role="status">
        <q-icon name="bi-lock" size="18px" class="fbar-ic" />
        <div class="col">
            <template v-if="isSuper">
                <b>{{ names }}</b> {{ features.off.length > 1 ? 'are' : 'is' }} switched off: read-only for everybody but you.
                <router-link :to="{ name: 'feature preference' }" class="fbar-link">Preference &gt; Features</router-link>
            </template>
            <template v-else>
                <b>{{ names }}</b> {{ features.off.length > 1 ? 'are' : 'is' }} read-only right now (switched off by the Superadmin): you can read
                {{ features.off.length > 1 ? 'them' : 'it' }}, but nothing new can be added or changed until {{ features.off.length > 1 ? 'they are' : 'it is' }} switched on again.
            </template>
        </div>
    </div>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted } from 'vue';
import { useAuthStore } from 'src/stores/auth-store';
import { useFeaturesStore } from 'src/stores/features-store';

const authStore = useAuthStore();
const features = useFeaturesStore();
const isSuper = computed(() => authStore.user?.role === 'super');
const names = computed(() => features.off.map(f => f.label).join(', '));

onMounted(() => features.start());
onBeforeUnmount(() => features.stop());
</script>

<style scoped>
.fbar { display: flex; align-items: flex-start; gap: 10px; margin-bottom: 16px; padding: 10px 16px; background: #FFF6E0; border: 1px solid #F3DC9B; border-radius: 14px; color: #6B4E00; font-size: 13px; line-height: 1.45; }
.fbar-ic { margin-top: 2px; flex: none; }
.fbar-link { margin-left: 6px; color: #204888; font-weight: 600; text-decoration: none; }
.fbar-link:hover { text-decoration: underline; }
</style>
