<template>
    <q-dialog persistent :model-value="modelValue" class="dialog dialog--wide" @update:model-value="v => emit('update:modelValue', v)" @before-show="emit('before-show')">
        <q-card>
            <q-card-section class="row items-center no-wrap">
                <div>
                    <div class="text-caption">{{ eyebrow }}</div>
                    <div class="text-h5 text-uppercase">{{ title }}</div>
                </div>
                <q-space />
                <q-btn v-if="!locked" unelevated round flat icon="bi-x-circle" v-close-popup />
            </q-card-section>

            <q-card-section class="col rc-split">
                <!-- the steps: one opens only when the ones before it are complete -->
                <aside class="rc-side">
                    <div class="rc-side-title">{{ isEdit ? 'Editing' : 'Creating' }}</div>
                    <ol class="wzs">
                        <li
                            v-for="(n, i) in navPages" :key="n.key" class="wzs-item"
                            :class="{ 'is-on': page === n.key, 'is-done': n.open && n.state === 'ok', 'is-bad': n.open && n.state === 'bad', 'is-locked': !n.open }"
                        >
                            <button type="button" class="wzs-btn" :disabled="!n.open" @click="emit('go', n.key)">
                                <span class="wzs-dot">
                                    <q-icon v-if="!n.open" name="bi-lock-fill" size="12px" />
                                    <q-icon v-else-if="n.state === 'bad'" name="bi-exclamation-lg" size="15px" />
                                    <q-icon v-else-if="n.state === 'ok'" name="bi-check-lg" size="15px" />
                                    <template v-else>{{ i + 1 }}</template>
                                </span>
                                <span class="wzs-text">
                                    <span class="wzs-label">{{ n.label }}</span>
                                    <span v-if="subOf(n)" class="wzs-sub">{{ subOf(n) }}</span>
                                </span>
                            </button>
                        </li>
                    </ol>
                </aside>

                <div class="wzd">
                    <div v-if="showStep" class="wzd-head">
                        <div class="wz-action" :style="{ '--wz-bg': info.bg, '--wz-fg': info.fg }">
                            <div class="wz-action-icon"><q-icon :name="info.icon" size="24px" /></div>
                            <div class="col" style="min-width: 0;">
                                <div class="wz-action-eyebrow">{{ isEdit && pages.length === 1 ? 'editing' : 'step ' + (pageIndex + 1) + ' of ' + pages.length }}</div>
                                <div class="wz-action-title">{{ info.title }}</div>
                                <div class="wz-action-hint">{{ info.hint }}</div>
                            </div>
                        </div>
                    </div>

                    <!-- the card is as tall as its content, up to the space there is; it is the only thing that scrolls -->
                    <div ref="cardEl" class="wzd-card"><slot /></div>

                    <!-- the right: the original side panel. What the current step needs, in ONE card; anything else that acts on the record (#rail) -->
                    <div class="wzd-aside">
                        <div class="rc-panel rc-panel--fill">
                            <div class="rc-reply">
                                <div class="rc-reply-grow">
                                    <slot name="rail" />
                                    <!-- looking at an existing record: nothing to validate or save yet (see the readonly-rail slot) -->
                                    <slot v-if="readonly" name="readonly-rail" />
                                    <template v-else>
                                        <div class="rc-cap">{{ isEdit ? 'before you save' : 'before it can be created' }}<span class="rc-count">{{ checks.filter(c => c.ok).length }} / {{ checks.length }}</span></div>
                                        <ValidationCards :pages="pages" :checks="checks" :page="page" :problems="isLast ? problems : []" :issues="pageIssues" @go="key => emit('go', key)" />
                                        <!-- under the checks: Cancel, while an existing record is being changed -->
                                        <slot name="rail-foot" />
                                    </template>
                                </div>
                            </div>
                        </div>
                    </div>

                    <!-- the footer: Back and Next, and on the LAST step the save button in place of Next. Text, not icons -->
                    <div class="wzd-foot">
                        <q-btn v-if="pageIndex > 0" flat no-caps color="grey-8" icon="bi-arrow-left" label="Back" @click="emit('step', -1)"><q-tooltip>Previous step</q-tooltip></q-btn>
                        <q-space />
                        <q-btn v-if="!isLast" unelevated no-caps color="primary" icon-right="bi-arrow-right" label="Next" class="rc-send" :disable="lockHint" @click="emit('step', 1)">
                            <q-tooltip v-if="lockHint">Fill in what this step needs first</q-tooltip>
                        </q-btn>
                        <q-btn
                            v-else-if="!readonly" no-caps unelevated color="primary" icon="bi-check-lg" :label="submitLabel"
                            class="rc-send" :disable="submitDisabled" @click="emit('submit')"
                        >
                            <q-tooltip v-if="submitDisabled && submitHint">{{ submitHint }}</q-tooltip>
                        </q-btn>
                        <!-- an action of the page itself, where the save button would be (for a record that is only looked at) -->
                        <slot name="foot-action" />
                    </div>
                </div>
            </q-card-section>

            <q-inner-loading :showing="loading">
                <q-spinner-ios color="primary" size="md" />
            </q-inner-loading>
        </q-card>
    </q-dialog>
</template>

<script setup>
import ValidationCards from 'src/components/ValidationCards.vue';
import { computed, ref, watch } from 'vue';

// The shell of every wizard dialog (office, user, holiday, feedback, discussion, poll...): the header, the steps on the left,
// the step's header and its card in the middle (the card is the only part that scrolls), ONE validation card on the right
// for the step being shown, and the buttons fixed in the footer (back, next, and the save button on the LAST step only).
// It owns no data: the section passes in the pages, the checks and what to do on submit.
const props = defineProps({
    modelValue: { type: Boolean, default: false },
    eyebrow: { type: String, default: '' },
    title: { type: String, default: '' },
    // [{ key, icon, label, open, state: '' | 'ok' | 'bad' }]
    pages: { type: Array, default: () => [] },
    page: { type: String, default: '' },
    // { icon, bg, fg, title, hint } of the page being shown
    info: { type: Object, default: () => ({}) },
    // [{ key, page, required, ok, title, detail }]
    checks: { type: Array, default: () => [] },
    // what went wrong when it was submitted or checked: shown inside the one validation card, on the last step (where it is submitted)
    problems: { type: Array, default: () => [] },
    // what the server refused when saving: [{ page, text }]. The page they belong to shows "Needs attention" in the steps and lists them in its card
    issues: { type: Array, default: () => [] },
    isEdit: { type: Boolean, default: false },
    // an existing record that is only being looked at: the panel on the right shows the readonly-rail slot instead of the checklist, and there is no save button
    readonly: { type: Boolean, default: false },
    lockHint: { type: Boolean, default: false },
    submitLabel: { type: String, default: 'save' },
    submitDisabled: { type: Boolean, default: false },
    submitHint: { type: String, default: '' },
    loading: { type: Boolean, default: false },
    // something is running that must not be interrupted: the close button is not shown
    locked: { type: Boolean, default: false },
    // the card at the top of the step ("step 1 of 5", its name and hint). The newer windows leave it out: the steps on the left already say it
    showStep: { type: Boolean, default: false },
});
const emit = defineEmits(['update:modelValue', 'before-show', 'go', 'step', 'submit']);

const pageIndex = computed(() => Math.max(0, props.pages.findIndex(p => p.key === props.page)));
const isLast = computed(() => pageIndex.value >= props.pages.length - 1);

// a step the server refused something on is marked like one that is not complete
const navPages = computed(() => props.pages.map(p => (props.issues.some(i => i.page === p.key) ? { ...p, state: 'bad' } : p)));
const pageIssues = computed(() => props.issues.filter(i => i.page === props.page).map(i => i.text));

// the small line under a step's name. Looking at or editing an existing record has no "to do": every page is free.
const subOf = (n) => {
    if (!n.open) return 'Locked';
    if (n.state === 'bad') return 'Needs attention';
    if (n.state === 'ok') return 'Done';
    if (props.page === n.key) return props.isEdit ? 'Current page' : 'Current step';
    return props.isEdit ? '' : 'To do';
};

// a new step starts at the top of its card
const cardEl = ref(null);
watch(() => props.page, () => { if (cardEl.value) cardEl.value.scrollTop = 0; });
defineExpose({ cardEl });
</script>
