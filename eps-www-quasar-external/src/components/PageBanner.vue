<template>
    <!-- the top of a list page, in the home page's colours: what it is, one line about it, and the things you can do -->
    <section class="pb">
        <div class="hm-wrap pb-in">
            <div class="pb-text">
                <span v-if="eyebrow" class="hm-badge">{{ eyebrow }}</span>
                <h1 class="pb-title">{{ title }}</h1>
                <p v-if="subtitle" class="pb-sub">{{ subtitle }}</p>
                <div v-if="$slots.default" class="pb-actions"><slot /></div>
            </div>
            <component :is="art" class="pb-art" aria-hidden="true" />
        </div>
    </section>
</template>

<script setup>
defineProps({
    art: { type: Object, required: true },
    eyebrow: { type: String, default: '' },
    title: { type: String, required: true },
    subtitle: { type: String, default: '' },
});
</script>
