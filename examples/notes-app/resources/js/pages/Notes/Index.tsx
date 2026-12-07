import { Head, Link } from '@inertiajs/react';

import AppLayout from '@/layouts/AppLayout';

export default function Index() {
    return (
        <AppLayout title="Notes">
            <Head title="Notes" />
            <p className="text-neutral-500">You have no notes yet.</p>
            <Link href="/notes/create" className="mt-4 inline-block underline underline-offset-4">
                New note
            </Link>
        </AppLayout>
    );
}
