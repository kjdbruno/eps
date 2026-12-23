// the colour of a feedback's side block
export const statusTone = (status) => ({ completed: 'green', cancelled: 'off', pending: 'gold', unassigned: 'gold' }[status] || 'blue');
