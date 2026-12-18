<template>
    <section v-if="card" class="vc-card" :class="{ 'vc-card--bad': card.bad, 'vc-card--ok': card.good }">
        <div class="vc-head">
            <q-icon :name="card.icon" size="16px" class="vc-ico" />
            <span class="vc-title">{{ card.label }}</span>
            <span class="vc-count">{{ card.done }} / {{ card.rules.length }}</span>
            <q-icon v-if="card.bad" name="bi-x-circle-fill" size="15px" class="vc-state vc-state--bad" />
            <q-icon v-else-if="card.good" name="bi-check-circle-fill" size="15px" class="vc-state vc-state--ok" />
            <q-icon v-else name="bi-dash-circle" size="15px" class="vc-state" />
        </div>
        <button
            v-for="c in card.rules" :key="c.key" type="button" class="vc-rule"
            :class="c.ok ? 'vc-rule--ok' : (c.required ? 'vc-rule--bad' : 'vc-rule--opt')" @click="emit('go', c.page)"
        >
            <q-icon :name="c.ok ? 'bi-check-circle-fill' : (c.required ? 'bi-x-circle-fill' : 'bi-dash-circle')" size="16px" />
            <span class="col">
                <span class="vc-rule-t">{{ c.title }}</span>
                <span class="vc-rule-d">{{ c.detail }}</span>
            </span>
        </button>
        <div v-if="!card.rules.length" class="vc-empty"><q-icon name="bi-check-circle" size="16px" /> Nothing to check on this step.</div>
        <!-- what was returned by the check or by the server: in this same card, never a second one -->
        <div v-if="shown.length" class="vc-problems">
            <div v-for="p in shown" :key="p"><q-icon name="bi-exclamation-circle" size="14px" /><span>{{ p }}</span></div>
        </div>
    </section>
    <section v-else-if="shown.length" class="vc-card vc-card--bad">
        <div class="vc-problems vc-problems--alone">
            <div v-for="p in shown" :key="p"><q-icon name="bi-exclamation-circle" size="14px" /><span>{{ p }}</span></div>
        </div>
    </section>
</template>

<script setup>
import { computed } from 'vue';

// The checklist on the right of a dialog that goes step by step: ONE CARD, for the step being shown, with the rules that
// step has to meet. A step with no rules of its own (the review) shows what is still missing from the earlier steps, or
// says everything is in place. Pressing a rule goes to the step it belongs to. Whatever the check or the server returned
// (problems) is listed at the bottom of the same card; while a rule is still missing the rules already say it, so it is not repeated.
//   pages    [{ key, label, icon, open }]            the steps, in order
//   checks   [{ key, page, required, ok, title, detail }]
//   page     the step being shown
//   problems [string]
//   issues   [string]  what the server refused on this step: always listed, and they make the card red
const props = defineProps({
    pages: { type: Array, default: () => [] },
    checks: { type: Array, default: () => [] },
    page: { type: String, default: '' },
    problems: { type: Array, default: () => [] },
    issues: { type: Array, default: () => [] },
});
const emit = defineEmits(['go']);

const card = computed(() => {
    const here = props.pages.find(p => p.key === props.page);
    if (!here && !props.checks.length) return null;
    const own = props.checks.filter(c => c.page === props.page);
    let rules = own;
    let label = here ? here.label : 'checks';
    let icon = (here && here.icon) || 'bi-circle';
    if (!own.length && props.checks.length) {
        // the review: what is still missing from the other steps (or all of them, ticked, when nothing is)
        const missing = props.checks.filter(c => c.required && !c.ok);
        rules = missing.length ? missing : props.checks.filter(c => c.required);
    }
    if (!rules.length && !props.problems.length && !props.issues.length) return null;
    const done = rules.filter(c => c.ok).length;
    const missing = rules.filter(c => c.required && !c.ok).length;
    return { label, icon, rules, done, bad: missing > 0 || props.issues.length > 0, good: !missing && !props.issues.length && done === rules.length && rules.length > 0 };
});

// what is listed under the rules: the check's problems (only while no rule already says it) and whatever the server refused
const shown = computed(() => {
    const ruleBad = card.value ? card.value.rules.some(c => c.required && !c.ok) : false;
    return [...(ruleBad ? [] : props.problems), ...props.issues];
});
</script>

<style scoped>
.vc-card { border: 1px solid #E6ECF5; border-radius: 12px; background: #fff; overflow: hidden; }
.vc-card--bad { border-color: #F3CFD2; }
.vc-card--ok { border-color: #CFE8D7; }
.vc-head { display: flex; align-items: center; gap: 8px; width: 100%; padding: 10px 12px; background: #F6F9FC; }
.vc-card--bad .vc-head { background: #FFF3F3; }
.vc-card--ok .vc-head { background: #F1FAF4; }
.vc-ico { color: #4C5C79; }
.vc-title { flex: 1; font-size: 12px; font-weight: 800; letter-spacing: .05em; text-transform: uppercase; color: #16233A; }
.vc-count { font-size: 11px; font-weight: 700; color: #6B7A99; }
.vc-state { color: #A9B4C7; }
.vc-state--ok { color: #1C8A3B; }
.vc-state--bad { color: #C0392B; }
.vc-rule { display: flex; align-items: flex-start; gap: 10px; width: 100%; padding: 9px 12px; border: 0; border-top: 1px solid #EEF2F8; background: #fff; text-align: left; font: inherit; cursor: pointer; }
.vc-rule:hover { background: #F8FAFD; }
.vc-rule > .q-icon { margin-top: 1px; }
.vc-rule-t { display: block; font-size: 13px; font-weight: 700; color: #16233A; }
.vc-rule-d { display: block; margin-top: 1px; font-size: 12px; color: #6B7A99; word-break: break-word; }
.vc-rule--ok > .q-icon { color: #1C8A3B; }
.vc-rule--bad > .q-icon { color: #C0392B; }
.vc-rule--bad { background: #FFF8F8; }
.vc-rule--opt > .q-icon { color: #A9B4C7; }
.vc-empty { display: flex; align-items: center; gap: 8px; padding: 12px; border-top: 1px solid #EEF2F8; font-size: 12.5px; color: #6B7A99; }
.vc-problems { display: flex; flex-direction: column; gap: 6px; padding: 10px 12px; border-top: 1px solid #F3CFD2; background: #FFF8F8; font-size: 12.5px; line-height: 1.4; color: #B3121F; }
.vc-problems--alone { border-top: 0; }
.vc-problems > div { display: flex; align-items: flex-start; gap: 6px; }
.vc-problems .q-icon { margin-top: 2px; flex: none; }
</style>
