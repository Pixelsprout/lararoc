import { router, usePage } from '@inertiajs/react';
import { useEffect, useState } from 'react';

import type { Toast } from '@/types';

const TOAST_MS = 4000;

function toastOf(flash: unknown): Toast | null {
    const toast = (flash as { toast?: Toast } | undefined)?.toast;
    return toast && typeof toast.message === 'string' ? toast : null;
}

/**
 * The shape of the `rust-react` kit hook: it reads `page.flash.toast` as `{ type, message }`.
 * The page flash is not kept in the browser history, so a reload or a back visit shows no toast.
 */
export function useFlashToast(): [Toast | null, () => void] {
    const { flash } = usePage();
    const [toast, setToast] = useState<Toast | null>(() => toastOf(flash));

    useEffect(() => router.on('flash', (event) => setToast(toastOf(event.detail.flash))), []);

    useEffect(() => {
        if (!toast) return;
        const timer = setTimeout(() => setToast(null), TOAST_MS);
        return () => clearTimeout(timer);
    }, [toast]);

    return [toast, () => setToast(null)];
}
