# Roc Signals is an optional frontend

The App can serve a Signals page and Inertia pages in the same Application. A Signals page uses the outcome conversion of [ADR 0024](0024-a-handler-states-its-outcome-type-and-the-route-constructor-converts-it.md). A Signals port connects Wasm to JavaScript. The App chooses the HTTP routes, media type and shared application contract.

## Considered options

- A second server would need to forward cookies, headers and errors.
- A required platform codec would tie every App to one protocol.
- Laravel serves public files as a fallback, but that fallback follows symbolic links and supplies no cache policy for the modules. Explicit routes let the Host reject links and serve the current build.

## Consequences

`HandleRocSignalsRequests` names an App module. The middleware still has no identity under [ADR 0004](0004-app-middleware-has-no-identity.md). The App checks the version only on its data routes. The version cannot establish identity or permission.

The starter pins the runtime and Wasm to one source revision. Its build runs through [Procfile.dev](0030-the-app-lists-its-dev-processes-in-procfile-dev.md). The default starter keeps Inertia and needs no Signals tools. Deploy the browser assets with the native executable.
