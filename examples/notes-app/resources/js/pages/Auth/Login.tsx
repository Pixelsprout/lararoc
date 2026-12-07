import { Head, Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';

export default function Login() {
    const form = useForm({ email: '', password: '' });

    const submit = (event: FormEvent) => {
        event.preventDefault();
        form.post('/login', { onFinish: () => form.reset('password') });
    };

    return (
        <div className="flex min-h-screen items-center justify-center bg-neutral-50 px-6 text-neutral-900">
            <Head title="Log in" />
            <form onSubmit={submit} className="grid w-full max-w-sm gap-4 rounded-lg border border-neutral-200 bg-white p-6">
                <h1 className="text-xl font-semibold">Log in to your account</h1>
                <Field
                    label="Email"
                    name="email"
                    type="email"
                    autoComplete="email"
                    required
                    autoFocus
                    value={form.data.email}
                    onChange={(event) => form.setData('email', event.target.value)}
                    error={form.errors.email}
                />
                <Field
                    label="Password"
                    name="password"
                    type="password"
                    autoComplete="current-password"
                    required
                    value={form.data.password}
                    onChange={(event) => form.setData('password', event.target.value)}
                    error={form.errors.password}
                />
                <button
                    type="submit"
                    disabled={form.processing}
                    className="rounded-md bg-neutral-900 px-4 py-2 text-sm font-medium text-white disabled:opacity-50"
                >
                    Log in
                </button>
                <p className="text-center text-sm text-neutral-500">
                    No account?{' '}
                    <Link href="/register" className="text-neutral-900 underline underline-offset-4">
                        Register
                    </Link>
                </p>
            </form>
        </div>
    );
}
