// The kind of help an SOS asks for. The list is managed in Preference → SOS categories; every alert the server sends
// carries its own kind, so a renamed or switched-off one still reads right.

// the signs a kind can be given (the server's list, drawn here with Bootstrap icons)
export const SOS_ICONS = {
    shield: 'bi-shield-fill', fire: 'bi-fire', medical: 'bi-heart-pulse-fill', rescue: 'bi-life-preserver',
    car: 'bi-car-front-fill', water: 'bi-water', power: 'bi-lightning-charge-fill', child: 'bi-person-arms-up',
    people: 'bi-people-fill', animal: 'bi-bug-fill', alert: 'bi-exclamation-triangle-fill', other: 'bi-three-dots',
};
// the colours offered; the first five are the starting categories'
export const SOS_COLORS = ['#2A78D6', '#EB6834', '#B3124B', '#1BA67A', '#7B57C2', '#204888', '#8A6D00', '#00696F', '#8C4A2F', '#4C5C79'];

const UNSAID = { label: 'Kind not said', icon: 'bi-question-circle', color: '#6B7A99', ink: '#6B7A99', bg: '#F1F5FB' };

// how a kind is drawn: its sign, its colour, a darker shade of it for words, and a pale one for behind them
export const sosKind = (kind) => (kind ? {
    label: kind.label,
    icon: SOS_ICONS[kind.icon] || SOS_ICONS.other,
    color: kind.color,
    ink: `color-mix(in srgb, ${kind.color} 72%, #000)`,
    bg: `color-mix(in srgb, ${kind.color} 13%, #fff)`,
} : UNSAID);
