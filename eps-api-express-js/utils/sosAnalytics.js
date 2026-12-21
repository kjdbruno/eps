// The figures behind the SOS charts: what was raised in a week, month or year, and how it was handled.
const moment = require('moment');

// the closing notes that have a button of their own on the staff app's close panel
const OUTCOMES = ['Help reached them', 'They are safe', 'False alarm', 'Could not reach them'];
const UNSAID = { code: null, label: 'Kind not said', icon: null, color: '#9AA6BD' };
// answered within this long counts as quick
const QUICK_SECONDS = 120;

const average = (list) => (list.length ? Math.round(list.reduce((a, b) => a + b, 0) / list.length) : null);
const seconds = (from, to) => Math.max(0, Math.round((new Date(to).getTime() - new Date(from).getTime()) / 1000));

// the columns of the chart over time: the days of the week or month, or the months of the year, up to today
const buckets = (range) => {
    const unit = range.period === 'year' ? 'month' : 'day';
    const format = { week: 'ddd', month: 'D', year: 'MMM' }[range.period];
    const list = [];
    for (const at = moment(range.sinceMoment); at.isSameOrBefore(range.referenceMoment, unit); at.add(1, unit)) {
        list.push({ key: at.format(unit === 'month' ? 'YYYY-MM' : 'YYYY-MM-DD'), label: at.format(format) });
    }
    return { unit, list, keyOf: (date) => moment(date).format(unit === 'month' ? 'YYYY-MM' : 'YYYY-MM-DD') };
};

// rows: the alerts raised in the range; kinds: a Map of code to kind
const summarise = (rows, kinds, range) => {
    const count = (status) => rows.filter((r) => r.status === status).length;
    const answered = rows.filter((r) => r.acknowledgedAt);
    const answerTimes = answered.map((r) => seconds(r.createdAt, r.acknowledgedAt));
    const closeTimes = rows.filter((r) => r.status === 'resolved' && r.closedAt).map((r) => seconds(r.createdAt, r.closedAt));

    const kindOf = (row) => kinds.get(row.category) || UNSAID;
    const used = new Map();
    rows.forEach((row) => {
        const kind = kindOf(row);
        if (!used.has(kind.code)) used.set(kind.code, { kind, rows: [] });
        used.get(kind.code).rows.push(row);
    });
    const byKind = [...used.values()]
        .map(({ kind, rows: own }) => ({
            code: kind.code, label: kind.label, icon: kind.icon, color: kind.color, count: own.length,
            answerSeconds: average(own.filter((r) => r.acknowledgedAt).map((r) => seconds(r.createdAt, r.acknowledgedAt))),
        }))
        .sort((a, b) => b.count - a.count || a.label.localeCompare(b.label));

    const time = buckets(range);
    const series = byKind.map((k) => {
        const own = used.get(k.code).rows;
        return { name: k.label, color: k.color, data: time.list.map((b) => own.filter((r) => time.keyOf(r.createdAt) === b.key).length) };
    });

    const byHour = Array(24).fill(0);
    const byWeekday = Array(7).fill(0); // Monday first
    rows.forEach((r) => {
        const at = new Date(r.createdAt);
        byHour[at.getHours()] += 1;
        byWeekday[(at.getDay() + 6) % 7] += 1;
    });

    const resolved = rows.filter((r) => r.status === 'resolved');
    const note = (r) => String(r.closeNote || '').trim();
    const outcomes = [
        ...OUTCOMES.map((label) => ({ label, count: resolved.filter((r) => note(r) === label).length })),
        { label: 'Other notes', count: resolved.filter((r) => note(r) && !OUTCOMES.includes(note(r))).length },
        { label: 'No note', count: resolved.filter((r) => !note(r)).length },
        { label: 'Cancelled by them', count: count('cancelled') },
    ].filter((o) => o.count);

    return {
        totals: {
            raised: rows.length,
            open: count('open'),
            responding: count('acknowledged'),
            resolved: count('resolved'),
            cancelled: count('cancelled'),
            answered: answered.length,
            quick: answerTimes.filter((s) => s <= QUICK_SECONDS).length,
            located: rows.filter((r) => r.latitude !== null && r.latitude !== undefined).length,
        },
        answerSeconds: average(answerTimes),
        closeSeconds: average(closeTimes),
        quickSeconds: QUICK_SECONDS,
        byKind,
        trend: { unit: time.unit, labels: time.list.map((b) => b.label), series },
        byHour,
        byWeekday,
        outcomes,
    };
};

module.exports = { summarise, OUTCOMES, QUICK_SECONDS };
