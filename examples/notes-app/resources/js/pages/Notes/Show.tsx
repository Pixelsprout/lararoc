import { Head, Link, router } from '@inertiajs/react';
import { ArrowLeft, Pencil, Trash2 } from 'lucide-react';

import { Button, buttonVariants } from '@/components/ui/button';
import { Card, CardContent, CardFooter } from '@/components/ui/card';
import {
    Dialog,
    DialogClose,
    DialogContent,
    DialogDescription,
    DialogFooter,
    DialogHeader,
    DialogTitle,
    DialogTrigger,
} from '@/components/ui/dialog';
import { Separator } from '@/components/ui/separator';
import AppLayout from '@/layouts/AppLayout';
import type { Note } from '@/types';

export default function Show({ note }: { note: Note }) {
    // The returned Promise keeps the button pending until the visit ends.
    const destroy = () =>
        new Promise<void>((resolve) => router.delete(`/notes/${note.id}`, { onFinish: () => resolve() }));

    return (
        <AppLayout
            title={note.title}
            actions={
                <Link href={`/notes/${note.id}/edit`} className={buttonVariants({ variant: 'outline' })}>
                    <Pencil />
                    Edit
                </Link>
            }
        >
            <Head title={note.title} />
            <Card>
                <CardContent>
                    {note.body ? (
                        <p className="whitespace-pre-wrap">{note.body}</p>
                    ) : (
                        <p className="text-muted-foreground">This note has no body.</p>
                    )}
                </CardContent>
                <Separator />
                <CardFooter className="text-xs text-muted-foreground">
                    Updated {new Date(note.updated_at).toLocaleString()}
                </CardFooter>
            </Card>
            <div className="mt-6 flex items-center justify-between gap-2">
                <Link href="/notes" className={buttonVariants({ variant: 'ghost' })}>
                    <ArrowLeft />
                    Back to notes
                </Link>
                <Dialog>
                    <DialogTrigger className={buttonVariants({ variant: 'destructive' })}>
                        <Trash2 />
                        Delete
                    </DialogTrigger>
                    <DialogContent>
                        <DialogHeader>
                            <DialogTitle>Delete this note?</DialogTitle>
                            <DialogDescription>You cannot undo this.</DialogDescription>
                        </DialogHeader>
                        <DialogFooter>
                            <DialogClose className={buttonVariants({ variant: 'secondary' })}>Cancel</DialogClose>
                            <Button variant="destructive" onClick={destroy}>
                                Delete note
                            </Button>
                        </DialogFooter>
                    </DialogContent>
                </Dialog>
            </div>
        </AppLayout>
    );
}
