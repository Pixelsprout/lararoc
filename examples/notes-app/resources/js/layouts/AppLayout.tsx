import { Link, usePage } from '@inertiajs/react';
import type { ReactNode } from 'react';

import type { SharedProps } from '@/types';

export default function AppLayout({ title, children }: { title: string; children: ReactNode }) {
    const { auth } = usePage<SharedProps>().props;

    return (
        <div className="min-h-screen bg-neutral-50 text-neutral-900">
            <header className="border-b border-neutral-200 bg-white">
                <nav className="mx-auto flex max-w-3xl items-center justify-between px-6 py-4">
                    <Link href="/notes" className="font-semibold">
                        Notes
                    </Link>
                    {auth.user && (
                        <div className="flex items-center gap-4 text-sm">
                            <span className="text-neutral-500">{auth.user.name}</span>
                            <Link href="/logout" method="post" as="button" className="underline underline-offset-4">
                                Log out
                            </Link>
                        </div>
                    )}
                </nav>
            </header>
            <main className="mx-auto max-w-3xl px-6 py-8">
                <h1 className="mb-6 text-2xl font-semibold">{title}</h1>
                {children}
            </main>
        </div>
    );
}
