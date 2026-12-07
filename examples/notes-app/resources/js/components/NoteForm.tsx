import { Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';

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
        <form onSubmit={onSubmit} className="grid gap-4 rounded-lg border border-neutral-200 bg-white p-6">
            <Field
                label="Title"
                name="title"
                required
                maxLength={255}
                autoFocus
                value={form.data.title}
                onChange={(event) => form.setData('title', event.target.value)}
                error={form.errors.title}
            />
            <div className="grid gap-1.5">
                <label htmlFor="body" className="text-sm font-medium">
                    Body
                </label>
                <textarea
                    id="body"
                    name="body"
                    rows={8}
                    aria-invalid={form.errors.body ? true : undefined}
                    className="rounded-md border border-neutral-300 bg-white px-3 py-2 text-sm outline-none focus:border-neutral-900 aria-invalid:border-red-600"
                    value={form.data.body}
                    onChange={(event) => form.setData('body', event.target.value)}
                />
                {form.errors.body && <p className="text-sm text-red-600">{form.errors.body}</p>}
            </div>
            <div className="flex items-center gap-4">
                <button
                    type="submit"
                    disabled={form.processing}
                    className="rounded-md bg-neutral-900 px-4 py-2 text-sm font-medium text-white disabled:opacity-50"
                >
                    {label}
                </button>
                <Link href={cancel} className="text-sm underline underline-offset-4">
                    Cancel
                </Link>
            </div>
        </form>
    );
}
