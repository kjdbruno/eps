<template>
    <!-- the counts, which are also the filters -->
    <div class="st" role="tablist">
        <button
            v-for="tab in tabs" :key="tab.value" type="button" role="tab" class="st-tab"
            :class="{ 'st-tab--on': modelValue === tab.value }" :aria-selected="modelValue === tab.value"
            @click="emit('update:modelValue', tab.value)"
        >
            <span class="st-ico"><q-icon :name="tab.icon" /></span>
            <span class="st-num">{{ tab.count }}</span>
            <span class="st-label">{{ tab.label }}</span>
        </button>
    </div>
</template>

<script setup>
defineProps({
    modelValue: { type: String, default: '' },
    // [{ value, label, count, icon }]
    tabs: { type: Array, default: () => [] },
});
const emit = defineEmits(['update:modelValue']);
</script>
