import { Head, Link } from '@inertiajs/react';

import AppLayout from '@/layouts/AppLayout';
import type { Note, Paginator } from '@/types';

export default function Index({ notes }: { notes: Paginator<Note> }) {
    return (
        <AppLayout title="Notes">
            <Head title="Notes" />
            <Link
                href="/notes/create"
                className="mb-6 inline-block rounded-md bg-neutral-900 px-4 py-2 text-sm font-medium text-white"
            >
                New note
            </Link>
            {notes.data.length === 0 ? (
                <p className="text-neutral-500">You have no notes yet.</p>
            ) : (
                <ul className="divide-y divide-neutral-200 rounded-lg border border-neutral-200 bg-white">
                    {notes.data.map((note) => (
                        <li key={note.id}>
                            <Link href={`/notes/${note.id}`} className="block px-4 py-3 hover:bg-neutral-50">
                                <span className="font-medium">{note.title}</span>
                                <span className="block text-xs text-neutral-500">
                                    Updated {new Date(note.updated_at).toLocaleString()}
                                </span>
                            </Link>
                        </li>
                    ))}
                </ul>
            )}
            {notes.last_page > 1 && (
                <nav aria-label="Pages" className="mt-6 flex flex-wrap items-center gap-1 text-sm">
                    {notes.links.map((link, index) =>
                        link.url ? (
                            <Link
                                key={index}
                                href={link.url}
                                preserveScroll
                                aria-current={link.active ? 'page' : undefined}
                                className="rounded-md px-3 py-1.5 hover:bg-neutral-200 aria-[current=page]:bg-neutral-900 aria-[current=page]:text-white"
                                dangerouslySetInnerHTML={{ __html: link.label }}
                            />
                        ) : (
                            <span
                                key={index}
                                className="px-3 py-1.5 text-neutral-400"
                                dangerouslySetInnerHTML={{ __html: link.label }}
                            />
                        ),
                    )}
                </nav>
            )}
        </AppLayout>
    );
}
