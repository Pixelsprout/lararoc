import { Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';
import { Button } from '@/components/ui/button';
import { Spinner } from '@/components/ui/spinner';
import AuthLayout from '@/layouts/AuthLayout';

export default function Login() {
    const form = useForm({ email: '', password: '' });

    const submit = (event: FormEvent) => {
        event.preventDefault();
        form.post('/login', { onFinish: () => form.reset('password') });
    };

    return (
        <AuthLayout title="Log in to your account" description="Enter your email and password to log in.">
            <form onSubmit={submit} className="grid gap-6">
                <Field
                    label="Email"
                    name="email"
                    type="email"
                    autoComplete="email"
                    placeholder="email@example.com"
                    required
                    autoFocus
                    value={form.data.email}
                    onValueChange={(value) => form.setData('email', value)}
                    error={form.errors.email}
                />
                <Field
                    label="Password"
                    name="password"
                    type="password"
                    autoComplete="current-password"
                    required
                    value={form.data.password}
                    onValueChange={(value) => form.setData('password', value)}
                    error={form.errors.password}
                />
                <Button type="submit" className="w-full" disabled={form.processing}>
                    {form.processing && <Spinner />}
                    Log in
                </Button>
                <p className="text-center text-sm text-muted-foreground">
                    No account?{' '}
                    <Link href="/register" className="text-foreground underline underline-offset-4">
                        Register
                    </Link>
                </p>
            </form>
        </AuthLayout>
    );
}
