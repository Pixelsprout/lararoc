import { Head, Link } from '@inertiajs/react';
import { ChevronRight, Plus } from 'lucide-react';

import { buttonVariants } from '@/components/ui/button';
import { Card, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import AppLayout from '@/layouts/AppLayout';
import type { Note, Paginator } from '@/types';

export default function Index({ notes }: { notes: Paginator<Note> }) {
    return (
        <AppLayout
            title="Notes"
            actions={
                <Link href="/notes/create" className={buttonVariants()}>
                    <Plus />
                    New note
                </Link>
            }
        >
            <Head title="Notes" />
            {notes.data.length === 0 ? (
                <Card>
                    <CardHeader>
                        <CardTitle>You have no notes yet</CardTitle>
                        <CardDescription>Create a note, and it shows here.</CardDescription>
                    </CardHeader>
                </Card>
            ) : (
                <Card className="gap-0 overflow-hidden py-0">
                    <ul className="divide-y">
                        {notes.data.map((note) => (
                            <li key={note.id}>
                                <Link
                                    href={`/notes/${note.id}`}
                                    className="flex items-center gap-4 px-6 py-4 transition-colors hover:bg-accent"
                                >
                                    <span className="min-w-0 flex-1">
                                        <span className="block truncate font-medium">{note.title}</span>
                                        <span className="block text-xs text-muted-foreground">
                                            Updated {new Date(note.updated_at).toLocaleString()}
                                        </span>
                                    </span>
                                    <ChevronRight className="size-4 text-muted-foreground" />
                                </Link>
                            </li>
                        ))}
                    </ul>
                </Card>
            )}
            {notes.last_page > 1 && (
                <nav aria-label="Pages" className="mt-6 flex flex-wrap items-center justify-center gap-1">
                    {notes.links.map((link, index) =>
                        link.url ? (
                            <Link
                                key={index}
                                href={link.url}
                                preserveScroll
                                aria-current={link.active ? 'page' : undefined}
                                className={buttonVariants({ variant: link.active ? 'outline' : 'ghost', size: 'sm' })}
                                dangerouslySetInnerHTML={{ __html: link.label }}
                            />
                        ) : (
                            <span
                                key={index}
                                className="px-3 text-sm text-muted-foreground"
                                dangerouslySetInnerHTML={{ __html: link.label }}
                            />
                        ),
                    )}
                </nav>
            )}
        </AppLayout>
    );
}
