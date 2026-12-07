import { Head, Link, router } from '@inertiajs/react';

import AppLayout from '@/layouts/AppLayout';
import type { Note } from '@/types';

export default function Show({ note }: { note: Note }) {
    const destroy = () => {
        if (confirm('Delete this note?')) router.delete(`/notes/${note.id}`);
    };

    return (
        <AppLayout title={note.title}>
            <Head title={note.title} />
            <article className="rounded-lg border border-neutral-200 bg-white p-6">
                {note.body ? (
                    <p className="whitespace-pre-wrap">{note.body}</p>
                ) : (
                    <p className="text-neutral-500">This note has no body.</p>
                )}
                <p className="mt-4 text-xs text-neutral-500">Updated {new Date(note.updated_at).toLocaleString()}</p>
            </article>
            <div className="mt-6 flex items-center gap-4 text-sm">
                <Link href={`/notes/${note.id}/edit`} className="rounded-md bg-neutral-900 px-4 py-2 font-medium text-white">
                    Edit
                </Link>
                <button type="button" onClick={destroy} className="text-red-600 underline underline-offset-4">
                    Delete
                </button>
                <Link href="/notes" className="underline underline-offset-4">
                    Back to notes
                </Link>
            </div>
        </AppLayout>
    );
}
