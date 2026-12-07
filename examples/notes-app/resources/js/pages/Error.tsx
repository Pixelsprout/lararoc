import { Head, Link } from '@inertiajs/react';
import { ArrowLeft, CircleAlert } from 'lucide-react';

import { Alert, AlertTitle } from '@/components/ui/alert';
import { buttonVariants } from '@/components/ui/button';
import AppLayout from '@/layouts/AppLayout';

interface Props {
    error: {
        status: number;
        message: string;
    };
}

export default function Error({ error }: Props) {
    return (
        <AppLayout title={`Error ${error.status}`}>
            <Head title={`Error ${error.status}`} />
            <Alert variant="destructive">
                <CircleAlert />
                <AlertTitle>{error.message}</AlertTitle>
            </Alert>
            <Link href="/notes" className={buttonVariants({ variant: 'ghost', className: 'mt-6' })}>
                <ArrowLeft />
                Back to notes
            </Link>
        </AppLayout>
    );
}
