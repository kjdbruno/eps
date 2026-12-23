import moment from 'moment';
import { useI18n } from 'vue-i18n';

// "open" on the server but past its end date is expired: it is shown as such everywhere, and counts as closed
export const stateOf = (item) => (item.status === 'open' && item.isExpired ? 'expired' : item.status);

// what a card's side block says about time: the days left, or why there is no number
export function useCountdown() {
    const { t, locale } = useI18n();
    return (item) => {
        void locale.value; // redraw when the language is switched
        if (stateOf(item) !== 'open') return { icon: 'bi-lock', text: t('card.closed') };
        if (!item.expiresAt) return { icon: 'bi-infinity', text: t('card.openEnded') };
        const days = moment(item.expiresAt).startOf('day').diff(moment().startOf('day'), 'days');
        return days <= 0 ? { icon: 'bi-alarm', text: t('card.closesToday') } : { big: days, text: t('card.daysLeft', days) };
    };
}
