import { reactive, watch } from 'vue';

// The year and the Week / Month / Year choice, shared by every page that has them (Home, Feedback, Discussion, Survey, CSM report, SOS,
// Report): what is picked on one page is still picked on the next. It is kept for this browser tab only (sessionStorage), so a new visit
// starts on the current year again.
const KEY = 'eps_period';
const PERIODS = ['week', 'month', 'year'];
const thisYear = new Date().getFullYear();

let saved = {};
try { saved = JSON.parse(sessionStorage.getItem(KEY) || '{}') || {}; } catch { saved = {}; }

export const sharedPeriod = reactive({
    period: PERIODS.includes(saved.period) ? saved.period : 'year',
    year: Number.isInteger(saved.year) && saved.year >= 2000 && saved.year <= thisYear ? saved.year : thisYear,
});

watch(sharedPeriod, (v) => {
    try { sessionStorage.setItem(KEY, JSON.stringify({ period: v.period, year: v.year })); } catch { /* storage may be off: it just is not remembered */ }
}, { deep: true });

// a page's own year and period refs follow the shared ones both ways
export const followSharedPeriod = (periodRef, yearRef, watchFn = watch) => {
    periodRef.value = sharedPeriod.period;
    yearRef.value = sharedPeriod.year;
    watchFn(periodRef, (v) => { sharedPeriod.period = v; });
    watchFn(yearRef, (v) => { sharedPeriod.year = v; });
};
