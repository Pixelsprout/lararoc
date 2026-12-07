import type { ComponentProps } from 'react';

import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';

interface Props extends Omit<ComponentProps<typeof Input>, 'name'> {
    label: string;
    name: string;
    error?: string;
}

export default function Field({ label, name, error, ...input }: Props) {
    return (
        <div className="grid gap-2">
            <Label htmlFor={name}>{label}</Label>
            <Input id={name} name={name} aria-invalid={error ? true : undefined} {...input} />
            {error && <p className="text-sm text-destructive">{error}</p>}
        </div>
    );
}
