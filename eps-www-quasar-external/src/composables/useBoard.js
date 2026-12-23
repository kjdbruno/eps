import moment from 'moment';
import { useI18n } from 'vue-i18n';

// "open" on the server but past its end date is expired: it is shown as such everywhere, and counts as closed
export const stateOf = (item) => (item.status === 'open' && item.isExpired ? 'expired' : item.status);

// when a discussion or survey stops taking answers, in words
export function useCloses() {
    const { t, locale } = useI18n();
    return (item) => {
        void locale.value; // redraw when the language is switched
        if (stateOf(item) !== 'open') return t('card.closed');
        if (!item.expiresAt) return t('card.noEnd');
        const days = moment(item.expiresAt).startOf('day').diff(moment().startOf('day'), 'days');
        return days <= 0 ? t('card.closesToday') : t('card.closesIn', { n: days }, days);
    };
}
