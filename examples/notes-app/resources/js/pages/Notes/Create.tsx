import { Head } from '@inertiajs/react';

import NoteForm from '@/components/NoteForm';
import AppLayout from '@/layouts/AppLayout';

export default function Create() {
    return (
        <AppLayout title="New note">
            <Head title="New note" />
            <NoteForm
                initial={{ title: '', body: '' }}
                submit={(form) => form.post('/notes')}
                label="Create note"
                cancel="/notes"
            />
        </AppLayout>
    );
}
