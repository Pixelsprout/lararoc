import { Link, usePage } from '@inertiajs/react';
import { LogOut, NotebookPen } from 'lucide-react';
import type { ReactNode } from 'react';

import { Avatar, AvatarFallback } from '@/components/ui/avatar';
import { buttonVariants } from '@/components/ui/button';
import { Toaster } from '@/components/ui/sonner';
import type { SharedProps } from '@/types';

function initials(name: string): string {
    return name
        .split(/\s+/)
        .filter(Boolean)
        .slice(0, 2)
        .map((part) => part[0].toUpperCase())
        .join('');
}

export default function AppLayout({
    title,
    actions,
    children,
}: {
    title: string;
    actions?: ReactNode;
    children: ReactNode;
}) {
    const { auth } = usePage<SharedProps>().props;

    return (
        <div className="min-h-svh bg-background text-foreground">
            <header className="border-b">
                <nav className="mx-auto flex h-16 max-w-3xl items-center justify-between px-6">
                    <Link href="/notes" className="flex items-center gap-2 font-medium">
                        <span className="flex size-8 items-center justify-center rounded-md bg-primary text-primary-foreground">
                            <NotebookPen className="size-4" />
                        </span>
                        Notes
                    </Link>
                    {auth.user && (
                        <div className="flex items-center gap-3 text-sm">
                            <Avatar className="size-7">
                                <AvatarFallback className="text-xs">{initials(auth.user.name)}</AvatarFallback>
                            </Avatar>
                            <span className="text-muted-foreground max-sm:hidden">{auth.user.name}</span>
                            <Link
                                href="/logout"
                                method="post"
                                as="button"
                                className={buttonVariants({ variant: 'ghost', size: 'sm' })}
                            >
                                <LogOut />
                                Log out
                            </Link>
                        </div>
                    )}
                </nav>
            </header>
            <main className="mx-auto max-w-3xl px-6 py-8">
                <div className="mb-6 flex items-center justify-between gap-4">
                    <h1 className="truncate text-2xl font-semibold tracking-tight">{title}</h1>
                    {actions}
                </div>
                {children}
            </main>
            <Toaster />
        </div>
    );
}
