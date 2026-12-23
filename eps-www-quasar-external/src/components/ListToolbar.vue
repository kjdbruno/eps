<template>
    <!-- filter, search and sort in one bar that stays on screen, then what the list is showing -->
    <div class="lt">
        <div class="lt-bar">
            <div class="lt-tabs" role="tablist">
                <button
                    v-for="tab in tabs" :key="tab.value" type="button" role="tab" class="lt-tab"
                    :class="{ 'lt-tab--on': filter === tab.value }" :aria-selected="filter === tab.value"
                    @click="emit('update:filter', tab.value)"
                >{{ tab.label }} <span>{{ tab.count }}</span></button>
            </div>
            <div class="lt-tools">
                <q-input outlined dense rounded clearable clear-icon="bi-x-circle-fill" :model-value="search" :placeholder="placeholder" :aria-label="placeholder" class="pt-search lt-search" @update:model-value="v => emit('update:search', v || '')">
                    <template v-slot:prepend><q-icon name="bi-search" size="xs" /></template>
                </q-input>
                <q-btn flat rounded no-caps color="primary" class="pt-more lt-sort" icon-right="bi-chevron-down" :label="currentSort.label" :aria-label="t('list.sortBy')">
                    <q-menu anchor="bottom right" self="top right" :offset="[0, 6]">
                        <q-list style="min-width: 200px">
                            <q-item-label header>{{ t('list.sortBy') }}</q-item-label>
                            <q-item v-for="s in sorts" :key="s.value" v-close-popup clickable :active="sort === s.value" @click="emit('update:sort', s.value)">
                                <q-item-section>{{ s.label }}</q-item-section>
                                <q-item-section v-if="sort === s.value" side><q-icon name="bi-check-lg" color="primary" /></q-item-section>
                            </q-item>
                        </q-list>
                    </q-menu>
                </q-btn>
                <q-btn v-if="refreshable" flat round color="primary" icon="bi-arrow-clockwise" class="lt-refresh" :aria-label="t('list.refresh')" :loading="loading" @click="emit('refresh')">
                    <q-tooltip>{{ t('list.refresh') }}</q-tooltip>
                </q-btn>
            </div>
        </div>
        <div v-if="total" class="lt-count">
            <span role="status">{{ t('list.showing', { shown, total }) }}</span>
            <q-btn v-if="filter || search" flat rounded no-caps color="primary" class="pt-more" icon-right="bi-x-lg" :label="t('list.clear')" @click="clear" />
        </div>
    </div>
</template>

<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
    // [{ value, label, count }]
    tabs: { type: Array, required: true },
    // [{ value, label }], the first is the usual order
    sorts: { type: Array, required: true },
    filter: { type: String, default: '' },
    search: { type: String, default: '' },
    sort: { type: String, required: true },
    placeholder: { type: String, default: '' },
    shown: { type: Number, default: 0 },
    total: { type: Number, default: 0 },
    refreshable: { type: Boolean, default: false },
    loading: { type: Boolean, default: false },
});
const emit = defineEmits(['update:filter', 'update:search', 'update:sort', 'refresh']);
const { t } = useI18n();
const currentSort = computed(() => props.sorts.find(s => s.value === props.sort) || props.sorts[0]);
const clear = () => { emit('update:filter', ''); emit('update:search', ''); };
</script>
