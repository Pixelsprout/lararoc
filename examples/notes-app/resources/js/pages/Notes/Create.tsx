import { Head, Link } from '@inertiajs/react';

import AppLayout from '@/layouts/AppLayout';

export default function Create() {
    return (
        <AppLayout title="New note">
            <Head title="New note" />
            <p className="text-neutral-500">Notes come in the next slice of the app.</p>
            <Link href="/notes" className="mt-4 inline-block underline underline-offset-4">
                Back to notes
            </Link>
        </AppLayout>
    );
}
