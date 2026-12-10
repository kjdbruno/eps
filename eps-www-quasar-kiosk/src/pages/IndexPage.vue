<template>
    <div class="kx-home">
        <div class="kx-hero">
            <div class="kx-hero-eyebrow">welcome to the eParticipation system</div>
            <div class="kx-hero-title">How can we help you today?</div>
            <div class="kx-hero-sub">Rate the service you just received. Tap the card below to begin. To file a concern, sign in to the citizen portal or the mobile app.</div>
        </div>

        <div class="kx-tiles">
            <div
                v-for="(mod, i) in modules" :key="mod.route"
                class="kx-tile" :class="{ 'kx-tile--main': i === 0 }"
                @click="router.push({ name: mod.route })"
            >
                <span class="kx-tile-ico"><q-icon :name="mod.icon" /></span>
                <div class="kx-tile-title">{{ mod.label }}</div>
                <div class="kx-tile-sub">{{ mod.description }}</div>
                <span class="kx-tile-go">{{ mod.cta }} <q-icon name="bi-arrow-right" /></span>
            </div>
        </div>

        <div class="kx-hint">
            <span><q-icon name="bi-clock" /> Takes about a minute</span>
            <span><q-icon name="bi-shield-check" /> Your answers stay private</span>
        </div>
    </div>
</template>

<script setup>
import { useRouter } from 'vue-router';

const router = useRouter();

const modules = [
    {
        label: 'Rate our service',
        route: 'feedback',
        icon: 'bi-emoji-smile',
        cta: 'Start now',
        description: 'Rate the service you just received — it takes about a minute and helps us improve.',
    },
];
</script>
