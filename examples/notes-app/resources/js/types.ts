export interface User {
    id: number;
    name: string;
    email: string;
}

/** The props that `HandleInertiaRequests.share!` gives every page. */
export interface SharedProps {
    [key: string]: unknown;
    auth: { user: User | null };
}

/** `Note.to_prop`. */
export interface Note {
    id: number;
    title: string;
    body: string | null;
    updated_at: string;
}

/** The laravel-rust `Paginator` JSON. A gap link has `page: null` and `url: null`. */
export interface Paginator<T> {
    data: T[];
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
    from: number | null;
    to: number | null;
    links: { url: string | null; label: string; page: number | null; active: boolean }[];
}

/** The page flash `toast` that the note handlers send. */
export interface Toast {
    type: 'success' | 'info' | 'warning' | 'error';
    message: string;
}
