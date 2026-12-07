import { Link } from '@inertiajs/react';

import AppLayout from '@/layouts/AppLayout';

interface Props {
    error: {
        status: number;
        message: string;
    };
}

export default function Error({ error }: Props) {
    return (
        <AppLayout title={String(error.status)}>
            <div className="rounded-lg border border-neutral-200 bg-white p-6">
                <p>{error.message}</p>
            </div>
            <div className="mt-6 text-sm">
                <Link href="/notes" className="underline underline-offset-4">
                    Back to notes
                </Link>
            </div>
        </AppLayout>
    );
}
