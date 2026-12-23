// "where it stands": the path a feedback takes, each step done / current / still to come. A cancelled one stops at the step it
// reached and shows a red cross after it. Used by the feedback window and by the cards in the lists.
export const feedbackSteps = (d, t) => {
    const active = (d.complaintOffices || []).filter(co => co.isActive);
    const answered = (d.responses || []).some(r => r.user?.role !== 'citizen');
    const reached = [
        true,                                                                                              // filed
        active.length > 0,                                                                                 // routed to an office
        active.some(co => co.receivedAt || ['received', 'ongoing', 'completed'].includes(co.status)),     // an office received it
        answered || active.some(co => ['ongoing', 'completed'].includes(co.status)),                       // someone responded
        d.status === 'completed',                                                                          // done
    ];
    const defs = [
        { label: t('myFeedback.stepFiled'), icon: 'bi-send' },
        { label: t('myFeedback.stepRouted'), icon: 'bi-diagram-3' },
        { label: t('myFeedback.stepReceived'), icon: 'bi-inbox' },
        { label: t('myFeedback.stepResponded'), icon: 'bi-chat-dots' },
        { label: t('myFeedback.stepDone'), icon: 'bi-flag' },
    ];
    const lastDone = reached.lastIndexOf(true);
    const steps = defs.map((def, i) => ({
        ...def,
        state: i <= lastDone ? 'done' : (i === lastDone + 1 && d.status !== 'cancelled' ? 'now' : 'todo'),
    }));
    if (d.status === 'cancelled') steps.push({ label: t('myFeedback.stepCancelled'), icon: 'bi-x-lg', state: 'bad' });
    return steps;
};
