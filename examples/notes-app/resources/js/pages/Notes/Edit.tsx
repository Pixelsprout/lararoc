import { Head } from '@inertiajs/react';

import NoteForm from '@/components/NoteForm';
import AppLayout from '@/layouts/AppLayout';
import type { Note } from '@/types';

export default function Edit({ note }: { note: Note }) {
    return (
        <AppLayout title="Edit note">
            <Head title={`Edit ${note.title}`} />
            <NoteForm
                initial={{ title: note.title, body: note.body ?? '' }}
                submit={(form) => form.put(`/notes/${note.id}`)}
                label="Save note"
                cancel={`/notes/${note.id}`}
            />
        </AppLayout>
    );
}
