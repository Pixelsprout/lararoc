import { Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';
import { Button, buttonVariants } from '@/components/ui/button';
import { Card, CardContent, CardFooter } from '@/components/ui/card';
import { Label } from '@/components/ui/label';
import { Spinner } from '@/components/ui/spinner';

interface Props {
    initial: { title: string; body: string };
    submit: (form: ReturnType<typeof useForm<{ title: string; body: string }>>) => void;
    label: string;
    cancel: string;
}

export default function NoteForm({ initial, submit, label, cancel }: Props) {
    const form = useForm(initial);

    const onSubmit = (event: FormEvent) => {
        event.preventDefault();
        submit(form);
    };

    return (
        <form onSubmit={onSubmit}>
            <Card>
                <CardContent className="grid gap-6">
                    <Field
                        label="Title"
                        name="title"
                        required
                        maxLength={255}
                        autoFocus
                        value={form.data.title}
                        onValueChange={(value) => form.setData('title', value)}
                        error={form.errors.title}
                    />
                    <div className="grid gap-2">
                        <Label htmlFor="body">Body</Label>
                        {/* The kit has no textarea component. These are the shadcn textarea classes. */}
                        <textarea
                            id="body"
                            name="body"
                            rows={8}
                            aria-invalid={form.errors.body ? true : undefined}
                            className="flex field-sizing-content min-h-32 w-full rounded-md border border-input bg-transparent px-3 py-2 text-base shadow-xs transition-[color,box-shadow] outline-none placeholder:text-muted-foreground focus-visible:border-ring focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:cursor-not-allowed disabled:opacity-50 aria-invalid:border-destructive aria-invalid:ring-destructive/20 md:text-sm dark:aria-invalid:ring-destructive/40"
                            value={form.data.body}
                            onChange={(event) => form.setData('body', event.target.value)}
                        />
                        {form.errors.body && <p className="text-sm text-destructive">{form.errors.body}</p>}
                    </div>
                </CardContent>
                <CardFooter className="gap-2">
                    <Button type="submit" disabled={form.processing}>
                        {form.processing && <Spinner />}
                        {label}
                    </Button>
                    <Link href={cancel} className={buttonVariants({ variant: 'ghost' })}>
                        Cancel
                    </Link>
                </CardFooter>
            </Card>
        </form>
    );
}
