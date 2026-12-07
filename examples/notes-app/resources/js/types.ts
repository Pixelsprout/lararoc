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
