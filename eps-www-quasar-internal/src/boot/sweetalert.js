// quasar-frontend/src/boot/sweetalert.js

import { boot } from 'quasar/wrappers';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import 'sweetalert2/src/sweetalert2.scss';

// The little messages that appear at the bottom right and go away by themselves. How they look is in
// app.scss ("Toasts"); the pause on hover is here.
const Toast = Swal.mixin({
    toast: true,
    position: 'bottom-end',
    showConfirmButton: false,
    showCloseButton: true,
    timer: 5000,
    timerProgressBar: true,
    didOpen: (toast) => {
        toast.onmouseenter = Swal.stopTimer;
        toast.onmouseleave = Swal.resumeTimer;
    },
});

// Export it directly
export { Toast };

const escapeHtml = (text) => String(text ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// One call for a plain message: `notify({ type: 'positive' | 'negative' | 'warning' | 'info', message, timeout })`.
// (The page never loaded Quasar's own Notify, so every message goes through the same toast.)
const LOOKS = {
    positive: { icon: 'success', title: 'done!' },
    negative: { icon: 'error', title: 'error!' },
    warning: { icon: 'warning', title: 'please note' },
    info: { icon: 'info', title: '' },
};
export const notify = ({ type = 'info', message = '', timeout } = {}) => {
    const look = LOOKS[type] || LOOKS.info;
    return Toast.fire({
        icon: look.icon,
        timer: timeout || 5000,
        html: `${look.title ? `<div class="text-h6 text-bold text-uppercase">${look.title}</div>` : ''}<div class="text-caption">${escapeHtml(message)}</div>`,
    });
};

// This part makes it available as this.$toast in components (for options API)
export default boot(({ app }) => {
    app.config.globalProperties.$toast = Toast;
});
