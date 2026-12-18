import { ref, watch } from 'vue';

// What a wizard dialog does when saving is refused (by the server, or because it could not be reached): the reasons are put
// on the step they belong to (the steps list marks that step "Needs attention" and its card lists them), and the dialog goes to
// the FIRST step that has one. They clear when the person changes something, and when the dialog is opened.
//
//   const saveIssues = useSaveIssues({ order: () => ['details', 'review'], goTo: key => wizard.page.value = key, pageOf: field => ..., clearOn: () => form })
//   in the catch:   saveIssues.report(error, 'The office could not be saved.')
//   (a third argument names the step to put reasons on when the server names no field: the upload on 'details', say)
//   in the dialog:  :issues="saveIssues.issues.value"
//
//   order    the steps, in order; reasons that belong to no field go on the LAST one (where it was saved) unless fallback says otherwise
//   goTo     (key) => open that step
//   fallback the step for a reason that names no field, when that step is in the dialog (else the last step)
//   pageOfText (text) => the step a reason belongs to when the server names no field, judging by what it says; optional
//   pageOf   (field) => the step a field of the form is on (the server names it: express-validator's `path`); optional
//   clearOn  a getter of what to watch: when it changes the reasons clear (the form); optional
export const useSaveIssues = ({ order, goTo, pageOf, pageOfText, fallback, clearOn }) => {
    const issues = ref([]);
    const clear = () => { issues.value = []; };
    if (clearOn) watch(clearOn, clear, { deep: true });

    const report = (error, fallback = 'It could not be saved. Please try again.', onPage) => {
        const data = error?.response?.data || {};
        const steps = order();
        const last = steps.includes(onPage) ? onPage : (steps.includes(fallback) ? fallback : steps[steps.length - 1]);
        const out = [];
        const add = (page, text) => {
            if (text && !out.some(i => i.page === page && i.text === text)) out.push({ page, text });
        };
        (Array.isArray(data.errors) ? data.errors : []).forEach(e => add((pageOf && pageOf(e.path || e.param)) || last, e.msg || e.message));
        if (!out.length) {
            const text = data.message || data.error || (error?.response ? fallback : 'Could not reach the server. Check the connection and try again.');
            add((pageOfText && pageOfText(text)) || last, text);
        }
        issues.value = out;
        const first = steps.find(k => out.some(i => i.page === k));
        if (first) goTo(first);
    };

    return { issues, report, clear };
};
