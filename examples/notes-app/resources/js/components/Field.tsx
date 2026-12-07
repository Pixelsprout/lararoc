import type { InputHTMLAttributes } from 'react';

interface Props extends InputHTMLAttributes<HTMLInputElement> {
    label: string;
    name: string;
    error?: string;
}

export default function Field({ label, name, error, ...input }: Props) {
    return (
        <div className="grid gap-1.5">
            <label htmlFor={name} className="text-sm font-medium">
                {label}
            </label>
            <input
                id={name}
                name={name}
                aria-invalid={error ? true : undefined}
                className="rounded-md border border-neutral-300 bg-white px-3 py-2 text-sm outline-none focus:border-neutral-900 aria-invalid:border-red-600"
                {...input}
            />
            {error && <p className="text-sm text-red-600">{error}</p>}
        </div>
    );
}
