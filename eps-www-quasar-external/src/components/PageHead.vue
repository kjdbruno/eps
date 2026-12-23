<template>
    <!-- the top of a page: what it is, one line about it, and the things you can do -->
    <header class="ph">
        <span class="ph-ico"><q-icon :name="icon" /></span>
        <div class="ph-text">
            <div v-if="eyebrow" class="ph-eyebrow">{{ eyebrow }}</div>
            <h1 class="ph-title">{{ title }}</h1>
            <p v-if="subtitle" class="ph-sub">{{ subtitle }}</p>
        </div>
        <div v-if="$slots.default" class="ph-actions"><slot /></div>
    </header>
</template>

<script setup>
defineProps({
    icon: { type: String, required: true },
    eyebrow: { type: String, default: '' },
    title: { type: String, required: true },
    subtitle: { type: String, default: '' },
});
</script>
