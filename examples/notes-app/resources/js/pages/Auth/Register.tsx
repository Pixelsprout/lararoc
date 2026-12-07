import { Head, Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';

export default function Register() {
    const form = useForm({ name: '', email: '', password: '', password_confirmation: '' });

    const submit = (event: FormEvent) => {
        event.preventDefault();
        form.post('/register', { onFinish: () => form.reset('password', 'password_confirmation') });
    };

    return (
        <div className="flex min-h-screen items-center justify-center bg-neutral-50 px-6 text-neutral-900">
            <Head title="Register" />
            <form onSubmit={submit} className="grid w-full max-w-sm gap-4 rounded-lg border border-neutral-200 bg-white p-6">
                <h1 className="text-xl font-semibold">Create an account</h1>
                <Field
                    label="Name"
                    name="name"
                    autoComplete="name"
                    required
                    value={form.data.name}
                    onChange={(event) => form.setData('name', event.target.value)}
                    error={form.errors.name}
                />
                <Field
                    label="Email"
                    name="email"
                    type="email"
                    autoComplete="email"
                    required
                    value={form.data.email}
                    onChange={(event) => form.setData('email', event.target.value)}
                    error={form.errors.email}
                />
                <Field
                    label="Password"
                    name="password"
                    type="password"
                    autoComplete="new-password"
                    required
                    value={form.data.password}
                    onChange={(event) => form.setData('password', event.target.value)}
                    error={form.errors.password}
                />
                <Field
                    label="Confirm password"
                    name="password_confirmation"
                    type="password"
                    autoComplete="new-password"
                    required
                    value={form.data.password_confirmation}
                    onChange={(event) => form.setData('password_confirmation', event.target.value)}
                    error={form.errors.password_confirmation}
                />
                <button
                    type="submit"
                    disabled={form.processing}
                    className="rounded-md bg-neutral-900 px-4 py-2 text-sm font-medium text-white disabled:opacity-50"
                >
                    Register
                </button>
                <p className="text-center text-sm text-neutral-500">
                    Already registered?{' '}
                    <Link href="/login" className="text-neutral-900 underline underline-offset-4">
                        Log in
                    </Link>
                </p>
            </form>
        </div>
    );
}
