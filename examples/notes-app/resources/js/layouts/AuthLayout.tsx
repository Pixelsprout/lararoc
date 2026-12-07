import { Head } from '@inertiajs/react';
import { NotebookPen } from 'lucide-react';
import type { ReactNode } from 'react';

import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';

interface Props {
    title: string;
    description: string;
    children: ReactNode;
}

export default function AuthLayout({ title, description, children }: Props) {
    return (
        <div className="flex min-h-svh flex-col items-center justify-center gap-6 bg-muted p-6 md:p-10">
            <Head title={title} />
            <div className="flex w-full max-w-sm flex-col gap-6">
                <div className="flex items-center gap-2 self-center font-medium">
                    <span className="flex size-8 items-center justify-center rounded-md bg-primary text-primary-foreground">
                        <NotebookPen className="size-4" />
                    </span>
                    Notes
                </div>
                <Card>
                    <CardHeader className="text-center">
                        <CardTitle className="text-xl">{title}</CardTitle>
                        <CardDescription>{description}</CardDescription>
                    </CardHeader>
                    <CardContent>{children}</CardContent>
                </Card>
            </div>
        </div>
    );
}
