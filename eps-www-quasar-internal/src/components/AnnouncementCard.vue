<template>
    <!-- an announcement as the citizens see it: the photo with its hearts, the title, when and where, and an arrow to open it -->
    <div class="an-card" :class="{ 'an-card--click': clickable, 'an-card--off': !item.isActive }" @click="clickable && emit('open', item)">
        <div class="an-photo">
            <img v-if="src" :src="src" alt="">
            <q-icon v-else name="bi-megaphone" size="40px" />
            <span class="an-heart"><q-icon name="bi-heart-fill" size="13px" /> {{ item.likeCount || 0 }}</span>
            <span v-if="!item.isActive" class="an-hidden">hidden</span>
        </div>
        <div class="an-title">{{ item.title || 'Untitled' }}</div>
        <div class="an-meta">
            <span>{{ dateText }}</span>
            <template v-if="item.place"><span class="an-sep">&bull;</span><span class="ellipsis">{{ item.place }}</span></template>
        </div>
        <div class="an-foot">
            <q-icon :name="kind.icon" size="15px" />
            <span class="an-kind">{{ kind.label }}</span>
            <q-space />
            <span class="an-go"><q-icon name="bi-arrow-right" size="18px" /></span>
        </div>
    </div>
</template>

<script setup>
import { computed } from 'vue';
import moment from 'moment';
import { ANNOUNCEMENT_KINDS } from 'src/utils/announcementKinds';

const props = defineProps({
    item: { type: Object, required: true },
    // a picture not saved yet (a local address), shown instead of the saved one
    preview: { type: String, default: '' },
    clickable: { type: Boolean, default: true },
});
const emit = defineEmits(['open']);

const src = computed(() => props.preview || (props.item.image ? `${process.env.VUE_APP_BACKEND_URL}${props.item.image}` : ''));
const kind = computed(() => ANNOUNCEMENT_KINDS.find(k => k.value === props.item.category) || ANNOUNCEMENT_KINDS[0]);
const dateText = computed(() => moment(props.item.eventDate || props.item.createdAt || undefined).format('MMM D, YYYY'));
</script>

<style scoped>
.an-card { display: flex; flex-direction: column; padding: 8px 8px 12px; border: 1px solid #E6ECF5; border-radius: 24px; background: #fff; box-shadow: 0 10px 26px -20px rgba(22, 35, 58, .55); min-width: 0; }
.an-card--click { cursor: pointer; transition: transform .15s, box-shadow .15s; }
.an-card--click:hover { transform: translateY(-2px); box-shadow: 0 16px 30px -18px rgba(22, 35, 58, .5); }
.an-card--off .an-photo img { filter: grayscale(1); opacity: .65; }
.an-photo { position: relative; display: flex; align-items: center; justify-content: center; aspect-ratio: 3 / 2; border-radius: 18px; overflow: hidden; background: #E5EEFC; color: #8AA3CE; }
.an-photo img { width: 100%; height: 100%; object-fit: cover; }
.an-heart { position: absolute; top: 10px; right: 10px; display: inline-flex; align-items: center; gap: 5px; height: 32px; padding: 0 11px; border-radius: 999px; background: #fff; color: #C0392B; font-size: 12px; font-weight: 700; }
.an-hidden { position: absolute; top: 10px; left: 10px; padding: 4px 10px; border-radius: 999px; background: #16233A; color: #fff; font-size: 10.5px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; }
.an-title { margin: 10px 8px 0; font-size: 15.5px; font-weight: 700; color: #16233A; line-height: 1.3; overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.an-meta { display: flex; align-items: center; gap: 6px; margin: 4px 8px 0; font-size: 12.5px; color: #8493AC; white-space: nowrap; min-width: 0; }
.an-sep { font-size: 9px; }
.an-foot { display: flex; align-items: center; gap: 6px; margin: auto 0 0 8px; padding-top: 8px; color: #16233A; }
.an-kind { font-size: 12.5px; font-weight: 600; text-transform: capitalize; }
.an-go { display: inline-flex; align-items: center; justify-content: center; width: 40px; height: 40px; border-radius: 50%; background: #16233A; color: #fff; }
</style>
