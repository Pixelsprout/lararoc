import { Link, useForm } from '@inertiajs/react';
import type { FormEvent } from 'react';

import Field from '@/components/Field';
import { Button } from '@/components/ui/button';
import { Spinner } from '@/components/ui/spinner';
import AuthLayout from '@/layouts/AuthLayout';

export default function Register() {
    const form = useForm({ name: '', email: '', password: '', password_confirmation: '' });

    const submit = (event: FormEvent) => {
        event.preventDefault();
        form.post('/register', { onFinish: () => form.reset('password', 'password_confirmation') });
    };

    return (
        <AuthLayout title="Create an account" description="Enter your details to create your account.">
            <form onSubmit={submit} className="grid gap-6">
                <Field
                    label="Name"
                    name="name"
                    autoComplete="name"
                    required
                    autoFocus
                    value={form.data.name}
                    onValueChange={(value) => form.setData('name', value)}
                    error={form.errors.name}
                />
                <Field
                    label="Email"
                    name="email"
                    type="email"
                    autoComplete="email"
                    placeholder="email@example.com"
                    required
                    value={form.data.email}
                    onValueChange={(value) => form.setData('email', value)}
                    error={form.errors.email}
                />
                <Field
                    label="Password"
                    name="password"
                    type="password"
                    autoComplete="new-password"
                    required
                    value={form.data.password}
                    onValueChange={(value) => form.setData('password', value)}
                    error={form.errors.password}
                />
                <Field
                    label="Confirm password"
                    name="password_confirmation"
                    type="password"
                    autoComplete="new-password"
                    required
                    value={form.data.password_confirmation}
                    onValueChange={(value) => form.setData('password_confirmation', value)}
                    error={form.errors.password_confirmation}
                />
                <Button type="submit" className="w-full" disabled={form.processing}>
                    {form.processing && <Spinner />}
                    Create account
                </Button>
                <p className="text-center text-sm text-muted-foreground">
                    Already registered?{' '}
                    <Link href="/login" className="text-foreground underline underline-offset-4">
                        Log in
                    </Link>
                </p>
            </form>
        </AuthLayout>
    );
}
