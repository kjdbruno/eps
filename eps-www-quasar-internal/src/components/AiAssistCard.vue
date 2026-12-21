<template>
    <div
        class="aic" :class="{ 'aic--busy': loading, 'aic--error': !!error, 'aic--compact': compact, 'aic--disabled': disable }"
        role="button" :tabindex="disable ? -1 : 0" :aria-busy="loading"
        @click="fire" @keydown.enter.prevent="fire" @keydown.space.prevent="fire"
    >
        <q-spinner-ios v-if="loading" :size="compact ? '20px' : '30px'" color="primary" />
        <q-icon v-else :name="error ? 'bi-arrow-clockwise' : icon" :size="compact ? '18px' : '30px'" />
        <div class="aic-text">
            <div class="aic-title">{{ loading ? (busyTitle || title) : (error ? 'Try again' : title) }}</div>
            <div v-if="loading ? busySub : (error || sub)" class="aic-sub">{{ loading ? busySub : (error || sub) }}</div>
        </div>
        <slot />
    </div>
</template>

<script setup>
// The one look for every "ask the AI" action in the staff app: a dashed card (like the upload zone) that is pressed to ask.
//   title / sub       what it offers, and one line on what it reads
//   busyTitle/busySub what it says while the AI is working
//   error             a message from the last try: the card turns red and offers "Try again"
//   compact           one line, for a toolbar or a header, instead of the tall centered card
const props = defineProps({
    title: { type: String, required: true },
    sub: { type: String, default: '' },
    busyTitle: { type: String, default: '' },
    busySub: { type: String, default: '' },
    icon: { type: String, default: 'bi-stars' },
    loading: { type: Boolean, default: false },
    disable: { type: Boolean, default: false },
    error: { type: String, default: '' },
    compact: { type: Boolean, default: false },
});
const emit = defineEmits(['click']);
const fire = () => { if (!props.loading && !props.disable) emit('click'); };
</script>

<style scoped>
.aic { display: flex; flex-direction: column; align-items: center; gap: 4px; padding: 16px; border: 2px dashed #C9D4E5; border-radius: 22px; background: #F6F9FC; color: #8493AC; text-align: center; cursor: pointer; transition: border-color .15s, background .15s, color .15s; outline: none; }
.aic:hover, .aic:focus-visible { border-color: var(--q-primary); background: #E5EEFC; color: var(--q-primary); }
.aic-title { font-size: 13.5px; font-weight: 700; color: #16233A; }
.aic-sub { font-size: 12.5px; }
.aic--busy { opacity: .75; cursor: progress; }
.aic--disabled { opacity: .55; cursor: not-allowed; }
.aic--error { border-color: #E4B4B4; background: #FDF3F3; color: #B23A3A; }
.aic--error:hover, .aic--error:focus-visible { border-color: #D64545; background: #FBEAEA; color: #B23A3A; }
.aic--compact { flex-direction: row; justify-content: center; gap: 10px; padding: 6px 18px; border-width: 1.5px; border-radius: 100px; text-align: left; }
.aic--compact .aic-text { display: flex; flex-direction: column; }
.aic--compact .aic-title { font-size: 13px; }
.aic--compact .aic-sub { display: none; }
</style>
