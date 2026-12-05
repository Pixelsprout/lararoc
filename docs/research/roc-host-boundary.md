# Roc host boundary: what Roc 0.1.0 and `roc-platform-template-rust` permit

Date: 2026-12-04. Ticket: "Roc host boundary".

## Sources and evidence labels

| Label | Meaning |
| --- | --- |
| **[V-src]** | Verified. A primary source states it. The source is cited. |
| **[V-exp]** | Verified. An experiment with the local `roc` 0.1.0 showed it on arm64 macOS. |
| **[INF]** | Inference. No source states it directly and no experiment proved it. |

Primary sources:

- Roc compiler source at tag `0.1.0` (commit `ee835686f9ea`), `github.com/roc-lang/roc`. Paths below named `roc:` refer to this tag.
- `roc-platform-template-rust` at commit `eb17ac6` (release 1.3.0). Paths below named `tpl:` refer to this commit.
- `roc-lang/basic-webserver` at commit `02929fa` (release 0.22.0), used only as a precedent.
- Local compiler: `/Users/braedenfoster/tools/roc-macos_apple_silicon-0.1.0/roc`. `roc version` prints `Roc compiler version 0.1.0`.

The experiments ran in a temporary scratch directory. The experiment code is not in this repository. The section "Experiment record" gives enough detail to repeat it.

## Short answers

1. **Stored handlers: yes.** A Roc function crosses the boundary only as `Box(function)`. The host can keep it, call it many times, and call it from many threads. Dev, speed, and size builds passed the test. Interpreter builds crashed.
2. **Memory rules.** The host supplies the allocator. Ownership moves with each value that crosses. Reference counts on host-visible values are atomic.
3. **Types.** Records, tags, tuples, lists, strings, numbers, `Box(T)`, and `Box(function)` cross. A bare function does not cross. An app-chosen type crosses only as an opaque `Box`.
4. **Blocking and async.** A hosted function can block. A Roc call can run inside a tokio task. Roc has no suspend point, so a blocking hosted function blocks the worker thread.
5. **Compiler.** Roc 0.1.0 builds and runs the template. Roc 0.1.0 regenerates the committed bindings byte for byte. The template's own tooling asks for a nightly, but the product does not.
6. **`roc glue`.** It generates one Rust file with layouts, ownership helpers, and `extern` declarations. It does not generate a typed call wrapper for `Box(function)`.

## 1. Can the host keep Roc functions and call them later from many threads?

### Rules

- **[V-src]** `Box(function)` is the erased callable. It is one heap allocation with a header and the capture. (`roc:design.md`, "Host ABI"; `roc:src/glue/README.md`.)
- **[V-exp]** The compiler rejects a bare function at the boundary. The error is "Host-visible functions must be boxed." The message permits two forms: the function as the immediate payload of its own `Box`, or a `Box` around a record, tuple, list, tag, or user type that holds the function.
- **[V-exp]** The platform can do the boxing. The app author writes plain lambdas in plain records. The platform wrapper maps each handler to `Box.box(r.handler)`. The app needs no `Box` and no Rust.
- **[V-src]** The host can call a callable after the provided function that returned it has returned. The host can call it more than once. A null `reuse` argument borrows the host's reference, so the host still owns the callable after the call. (`roc:test/provided-callable-host/platform/host.zig`, regression tests for issues 10775 and 12025.)
- **[V-src]** Reference counts are atomic "because the host may share a Roc value across threads". Roc code is "single-threaded within one host call". (`roc:design.md`, "Thread-Confined Reference Counts".)
- **[V-src]** Optimized builds downgrade a count to non-atomic only for allocations that the compiler proves are never host-visible. Seeds for host visibility include root parameters, root returns, hosted-call arguments and results, and erased-callable procedures. (Same section.)
- **[V-src]** The compiled runtime holds no mutable shared state: "no cache, no lock, no atomic, and no thread-local". Static data is immutable. (`roc:design.md`, "Runtime".)
- **[V-src]** The glue risk register says "runtime matrix documents that current glue hosts are single-threaded". Roc's own tests do not run a multi-threaded host. (`roc:src/glue/README.md`, "ABI Risk Register".)
- **[V-src]** `basic-webserver` is the official precedent. Its Rust host uses a tokio multi-thread runtime. It shares one `Box(Context)` across requests and marks it `Send` and `Sync`. It calls one provided entry point, `roc_respond_for_host`, per request. (`basic-webserver:src/http_server.rs`, `platform/main.roc`.)

### Experiment result

**[V-exp]** A platform returned `List({ path : Str, handler : Box(Str => Str) })` from one provided function. The Rust host retained each handler and then ran these loads:

| Load | dev (`roc app.roc`) | `--opt=speed` | `--opt=size` | `--opt=interpreter` |
| --- | --- | --- | --- | --- |
| 8 OS threads x 50,000 calls of one capturing handler | pass | pass | pass | pass |
| 2,000 tokio tasks on 4 workers, direct call | pass | pass | pass | pass |
| Call of a handler that has no capture | pass | pass | pass | **SIGSEGV** |
| Live allocation count returns to 0 after drop | pass | pass | pass | not reached |

The handler captured a heap string and called a hosted effect. Each result was checked for the correct content.

### Limits and workaround

- **[V-exp]** Interpreter mode crashed on the first call of a capture-free boxed callable, on the main thread. The cause is not known. The hand-written call passes a `RocHost`, which lacks the interpreter's `hosted_fns` table. **[INF]** That mismatch is a likely cause.
- **[V-src]** The interpreter shim guards its state with one mutex. **[INF]** Interpreter mode therefore gives no parallel speedup.
- **[INF]** The test proves the design works on one machine and one compiler version. It does not prove the absence of data races. Roc's ThreadSanitizer test covers the builtins' atomic counts only (`roc:src/builtins/atomic_rc_test.zig`).
- **Workaround, if stored callables fail later.** Export one entry point such as `respond_for_host! : U64, Request, Box(State) => Response`. The host passes a route id. Roc code dispatches to the handler. `basic-webserver` and `roc:test/glue/app-model` use this shape. **[V-src]** This shape needs no host-side erased call and is the path that Roc's own tests exercise most.
- **[INF]** A hybrid is the safest design. The app returns route data once. The host builds the router from the data. Each request enters Roc through one provided function that takes the route index.

## 2. Memory, allocation, and reference-count rules

### Allocation

- **[V-src]** The host defines six linker symbols: `roc_alloc`, `roc_dealloc`, `roc_realloc`, `roc_dbg`, `roc_expect_failed`, `roc_crashed`. Compiled Roc code calls them directly. (`tpl:src/roc_platform_abi.rs`, "Runtime Symbols"; `roc:src/builtins/host_abi.zig`.)
- **[V-src]** `roc_alloc` and `roc_realloc` must never return null. A host that cannot allocate must stop the Roc program.
- **[V-src]** `roc_dealloc` receives no length, because seamless slices make the length unknown. The template's `DefaultAllocators` store the size in front of each block and use the Rust global allocator.
- **[V-src]** `roc_crashed` must never return. Roc code traps after the call. A platform host exits the process. A host that must keep running has to `longjmp` out.
- **[INF]** The allocator symbols are process-global and carry no context argument. A per-request arena needs a thread-local in the host, and that breaks if a value moves to another thread.
- **[INF]** The Rust global allocator is thread-safe, so the default allocators are safe for a multi-thread server.

### Ownership

- **[V-src]** Roc transfers ownership of each refcounted argument to a hosted function. The host must release each one exactly once, or move it into storage or into the result.
- **[V-src]** A hosted function returns exactly one owned reference to Roc.
- **[V-src]** A provided function takes owned arguments and returns an owned result. (`roc:design.md`, "Pinned Signatures".)
- **[V-src]** If the host keeps an argument and also stores a copy, the host must `incref` the copy.
- **[V-src]** Releasing a container releases its elements only when the container's own count reaches zero. The generated list release claims the last reference atomically before it reads any element.
- **[V-exp]** An erased call consumes its arguments. The allocation count showed that the callee freed the heap `Str` argument. The host must not release the argument after the call.
- **[V-exp]** An erased call returns an owned result. The host must release it.
- **[V-src]** A value with refcount 0 is static data. Retain and release do nothing to it. Top-level Roc constants arrive this way.
- **[V-src]** The host cannot release a `Box` or `List` over an app-chosen (opaque) type. Only compiled Roc code knows the layout. The platform must provide a Roc function that takes ownership, for example `release_model_for_host : Box(Model) -> {}`. (`roc:src/glue/README.md`, "Values Only Roc Can Release".)

### Reference counts

- **[V-src]** The count sits one word before the data pointer. A seamless slice does not point at the allocation base, so the helpers recover the base first.
- **[V-src]** A list of refcounted elements carries one more header word for the element count.
- **[V-src]** The generated Rust helpers use `AtomicIsize` for every retain and release.
- **[INF]** Do not hand-write layouts or counts. Use the generated helpers and regenerate them after each compiler change.

## 3. Which types can cross?

| Type | Crosses? | Host view | Evidence |
| --- | --- | --- | --- |
| Integers, floats, `Bool`, `Dec` | Yes, by value | native scalars, `RocDec` | [V-src] glue output |
| `Str` | Yes | `RocStr`, 3 words, small-string form inline | [V-src] |
| `List(T)` | Yes | `RocList<T>` | [V-src], [V-exp] |
| Record, tuple | Yes, by value | `#[repr(C)]` struct. The compiler chooses the field order, not the source. | [V-exp] |
| Tag union, `Try` | Yes, by value | payload union plus discriminant. A payload-free union becomes a `#[repr(u8)]` enum. | [V-src], [V-exp] |
| `Box(T)`, concrete `T` | Yes | pointer to payload | [V-src] |
| `Box(function)` | Yes | `RocErasedCallable`: header (`callable_fn_ptr`, `on_drop`, `on_copy`, `capture_size`) plus capture | [V-src], [V-exp] |
| Bare function | **No** | compile error | [V-exp] |
| App-chosen type (`[Model : model] for ...`) | Only inside `Box` | opaque `RocBox`. The host can retain, move, and return it. | [V-src] |
| Type variable in a hosted function | Only inside `Box` | opaque pointer | [V-src] `roc:docs/langref/modules.md` |
| Opaque host handle | Yes, as `Box(U64)` that holds a raw pointer | the host supplies a teardown callback | [V-src] comment on `decref_box_with` |
| `Dict`, `Set` | Not as a readable layout | opaque only | [V-src] risk register |

Notes:

- **[V-exp]** Glue generated structs for `Request` and `Response` records that appear only inside a `Box(Request => Response)` signature. Nested `List((Str, Str))` and `List(U8)` fields had correct types.
- **[V-exp]** An anonymous record gets a hash name such as `AnonStruct88548278add9635a`. **[INF]** Use nominal types (`Route := {...}`) in the platform so the Rust names stay stable.
- **[V-exp]** A `requires` entry can be a plain value, for example `routes : List({...})`. It does not have to be a function.
- **[V-src]** Hosted functions must be effectful (`=>`). Every hosted declaration must appear in the `hosted` section.
- **[V-src]** `basic-webserver` documents a glue defect: glue mis-sizes an aggregate that holds an unresolved type variable by value. Keep app-chosen types inside `Box`.

## 4. Can hosted functions block? Can a Roc call run inside an async task?

- **[V-src]** A hosted function is a plain synchronous C call. Roc 0.1.0 has no suspend or resume. The language reference says the pieces for platform-scheduled concurrency "are planned for after 0.1.0". (`roc:docs/langref/platforms.md`, "Performance benefits".)
- **[V-exp]** A hosted function can block. A handler that slept 50 ms inside a hosted function ran correctly.
- **[V-exp]** A Roc call runs inside a tokio task without error.
- **[V-exp]** A blocking hosted function blocks its tokio worker. 16 handlers of 50 ms each on 4 workers took 211 ms. The same load through `spawn_blocking` took 55 ms.
- **[INF]** A hosted function cannot `.await`. To reach async Rust (database, HTTP client) it must call `Handle::block_on`, and that is only legal off the async worker threads.
- **[INF]** Run every Roc handler call on a blocking thread (`spawn_blocking` or a fixed pool). `basic-webserver` uses a dedicated `roc_executor` pool for this purpose. **[V-src]**
- **[INF]** Roc code runs on the calling thread's stack. A tokio worker has a 2 MiB default stack. A dedicated pool lets the host choose the stack size.
- **[V-src]** A Roc `crash` (for example integer overflow) calls `roc_crashed`, which must not return. **[INF]** One bad request therefore ends the whole server unless the host uses `longjmp`, and `longjmp` leaks that request's allocations.
- **[V-src]** The template sets `panic = "abort"`. **[INF]** A Rust panic inside a hosted function also ends the process.

## 5. Is the local `roc` the compiler the template needs? Build steps

### Compiler

- **[V-src]** Template release 1.3.0 targets nightly `nightly-2026-11-20-3b29392`. Roc 0.1.0 was tagged from a commit dated 2026-11-23 and released 2026-11-30. (`tpl:docs/releases/1.3.0.adoc`; GitHub releases of `roc-lang/roc`.)
- **[V-src]** "The platform does not pin your compiler." (`tpl:docs/getting-started.adoc`.)
- **[V-exp]** Roc 0.1.0 built and ran `examples/hello_world` against a host built from the template checkout, with `roc app.roc` and with `roc build`.
- **[V-exp]** `roc glue` 0.1.0 with `RustGlue.roc` from the 0.1.0 source produced a file identical to the committed `src/roc_platform_abi.rs`. The only difference was one trailing blank line, which the template's script strips.
- **[V-src]** The template's `scripts/bindings.roc` requires `roc version` to equal `Roc compiler version nightly-...`. That check fails with 0.1.0. The repository scripts also need Blueprint, Nix, and a pinned `roc-stable`. **[V-exp]** None of these is needed to build the host or an app.
- **Conclusion:** Roc 0.1.0 is sufficient. Skip the Blueprint tooling.
- **[V-src]** The 0.1.0 macOS archive does not ship the glue specs. `RustGlue.roc` comes from the source archive `roc-source-0.1.0.tar.gz`, directory `src/glue/src/`. It uses `platform glue`, which is embedded in the compiler.

### Build steps (verified on arm64 macOS)

1. Write `platform/main.roc` with `requires`, `provides`, `hosted`, and `targets`.
2. Generate bindings: `roc glue <roc-source>/src/glue/src/RustGlue.roc <out-dir> platform/main.roc`.
3. Copy `<out-dir>/roc_platform_abi.rs` to `src/roc_platform_abi.rs`.
4. Set `crate-type = ["staticlib"]` and `[lib] name = "host"` in `Cargo.toml`.
5. Implement each hosted symbol and the six runtime symbols as `#[no_mangle] pub extern "C"`. Export a C `main`.
6. Run `cargo build --release --lib`.
7. Copy `target/release/libhost.a` to `platform/targets/arm64mac/libhost.a`.
8. Run `roc app/main.roc`, or `roc build app/main.roc`.

For Linux, build with `--target x86_64-unknown-linux-musl` or `aarch64-unknown-linux-musl`. The musl targets also need `rcrt1.o`, `libc.a`, `libunwind.a`, `libzigc.a`, and `libcompiler_rt.a` from a static-PIE link. The template downloads them as pinned release assets. (`tpl:docs/linker-inputs.adoc`.)

### Linking a large crate

- **[V-src]** Roc does the final link. It takes nothing from the machine's toolchain. A macOS target links only `libSystem` plus the frameworks found in a `macos-sysroot` directory that the platform provides. (`roc:docs/langref/modules.md`, "targets"; `roc:src/cli/linker.zig`.)
- **[V-exp]** A host with tokio (`rt-multi-thread`, `net`, `time`) linked and ran. `libhost.a` was 6.7 MB. The final binary was 567 KB.
- **[V-exp]** A host that called one CoreFoundation function failed to link: `undefined symbol: _CFAbsoluteTimeGetCurrent`.
- **[V-src]** The `laravel-rust` lockfile holds 488 packages. They include `core-foundation`, `security-framework`, `libsqlite3-sys`, `ring`, `rustls`, `sqlx`, `axum`, and `tokio`.
- **[INF]** The framework crates will fail the Roc link on macOS unless the platform ships `targets/macos-sysroot` with `.tbd` stubs for each framework, or disables the features that pull them in. `basic-webserver` avoids frameworks: it uses `rustls` with `ring`, WebPKI roots, and bundled SQLite.
- **[INF]** Any crate that links a system dynamic library other than `libSystem` has the same problem. On Linux musl every C dependency must be static.
- **[V-src]** Roc's optimized backend declares hosted imports weak. A multi-member archive can fail to extract a hosted symbol that only the app references. `basic-webserver` documents this and uses one code-generation unit for its debug profile. The template's `lto = true` release profile avoids it. (`basic-webserver:Cargo.toml` comment.)
- **[V-src]** Host objects must be position-independent.

### Alternative: let cargo or the system linker do the final link

- **[V-src]** A target can set `output: Archive`. Roc then writes a static archive that holds the host inputs, the compiled app, and the builtins. `output: Shared` writes a shared library.
- **[V-exp]** With `output: Archive`, `roc build` wrote `libapp.a`. The system `clang` linked it with `-framework CoreFoundation`, and the result ran all tests.
- **[INF]** This path removes the framework limit. It costs the `roc app.roc` one-command workflow, because a second link step must run after `roc build`.
- **Environment note [V-exp]:** on this machine, `clang` fails against `MacOSX27.2.sdk` ("unknown architecture" in the `.tbd` files). Setting `SDKROOT` to `MacOSX26.5.sdk` fixed the link. `rustc` links normally.

## 6. What does `roc glue` give a Rust host?

Command: `roc glue <GLUE_SPEC> <GLUE_DIR> [ROC_FILE]`. It has no `--target` flag. The output is the same on every machine.

**[V-src] / [V-exp]** `RustGlue.roc` writes one file, `roc_platform_abi.rs`, with:

- `RocStr`, `RocList<T>`, `RocBox`, `RocDec`, SIMD types, and `RocErasedCallable`, each with compile-time size and offset assertions for 32-bit and 64-bit.
- One `#[repr(C)]` struct, union, or enum for each record and tag union that is reachable from a signature.
- `incref` and `decref` for every generated type, and a `decref_list_of_*` function for each list type.
- `RocOwned<T, P>`, an owning wrapper that releases on `Drop`, and a `*_owned` wrapper for each provided function whose result has a full release plan.
- `extern "C"` declarations for the runtime symbols, each hosted symbol, and each provided entry point. Each hosted declaration carries a doc comment that states the ownership rule and the exact release call.
- `DefaultAllocators`, `DefaultHandlers`, and `make_roc_host`.
- `RocOpaqueList` and `RocHeldList<T>` for values that only Roc can release. These have retain but no release.

Gaps:

- **[V-exp]** Glue generates no typed call wrapper for `Box(function)`. It gives `roc_erased_callable_payload_ptr` and `roc_erased_callable_capture_ptr` only. The host writes the call by hand. The risk register lists "Generated callable wrapper APIs" as required support, so a wrapper may arrive later. **[INF]**
- **[V-exp]** Glue generates no argument struct for an erased callable's signature. The host declares `#[repr(C)] struct { arg0, arg1, ... }` by hand. The `arg0` naming follows the Zig test host. **[V-src]**
- **[V-src]** The helper context `RocHost` is not passed to compiled Roc code, except as the first argument of an erased call.
- **[INF]** Commit the generated file and regenerate it on every compiler upgrade. The Roc ABI is not stable across versions.

Hand-written erased call that passed the tests (**[V-exp]**):

```rust
#[repr(C)]
struct StrArgs { arg0: RocStr }

// `Box(Str => Str)`. The callee consumes `args`. The host owns the result.
unsafe fn call(callable: RocErasedCallable, input: RocStr, host: &mut RocHost) -> RocStr {
    let args = StrArgs { arg0: input };
    let mut ret = core::mem::MaybeUninit::<RocStr>::uninit();
    let mut desc: *const c_void = core::ptr::null();
    let payload = roc_erased_callable_payload_ptr(callable);
    ((*payload).callable_fn_ptr)(
        host,
        ret.as_mut_ptr() as *mut u8,
        &args as *const StrArgs as *const u8,
        roc_erased_callable_capture_ptr(callable),
        core::ptr::null_mut(), // null reuse: borrow, do not consume the callable
        &mut desc,
    );
    ret.assume_init()
}
```

## Consequences for "app as data"

- The idea is feasible in Roc 0.1.0. The app returns a list of route records. The platform boxes each handler. The host builds the router and calls the handlers per request.
- Prefer one provided dispatch function with a route index over direct erased calls. It removes the hand-written call, it is the tested path, and it works in interpreter mode. **[INF]**
- If the host stores callables, release each one through a Roc function or `decref_erased_callable`, and never run with `--opt=interpreter`.
- Run handler calls on blocking threads.
- Decide the macOS link strategy before adding `laravel-rust`: framework stubs in `macos-sysroot`, a feature set without frameworks, or `output: Archive` with a second link step.

## Risks, in order

1. **Final link of `laravel-rust`.** Roc's linker accepts only the listed inputs, `libSystem`, and bundled frameworks. A 488-package dependency tree with `security-framework` and `core-foundation` will not link on macOS without extra work. The failure is verified for one framework symbol.
2. **No async boundary.** Every hosted effect is synchronous. Database and HTTP effects need `block_on` on a blocking pool. Throughput depends on the pool size.
3. **Crash containment.** A Roc `crash` or a Rust panic ends the process.
4. **Hand-written erased-call ABI.** It is unchecked by the compiler, absent from the glue output, and it crashed in interpreter mode.
5. **Thread safety is tested lightly upstream.** Roc's own glue hosts are single-threaded. The design intends multi-thread sharing, and one official platform depends on it.
6. **ABI churn.** Roc is at 0.1.0. Bindings must be regenerated on each upgrade.

## Experiment record

All experiments used Roc 0.1.0, rustc 1.100.1, arm64 macOS.

1. **Template build.** `cargo build --release --locked --lib` in a copy of the template. Copied `libhost.a` to `platform/targets/arm64mac/`. `roc examples/hello_world/main.roc` printed `Hello, World!`.
2. **Bindings.** `roc glue RustGlue.roc out platform/main.roc`, then `diff` against `src/roc_platform_abi.rs`. One trailing blank line differed.
3. **Routes as data.** Platform header:

   ```roc
   requires { routes : {} -> List({ path : Str, handler : Str => Str }) }
   provides { "roc_routes": routes_for_host, "roc_drop_handler": drop_handler_for_host }
   hosted { "roc_log": Host.log!, "roc_sleep_ms": Host.sleep_ms! }
   ```

   `routes_for_host` maps each handler to `Box.box(r.handler)`. The host calls `roc_routes()`, retains each handler with `incref_erased_callable`, releases the list, and wraps each handler in `Arc`. `Drop` passes the handler to `roc_drop_handler`.
4. **Ownership probe.** The host counted `roc_alloc` and `roc_dealloc`. Counts: 1 before, 2 after the argument was built, 2 after the call, 1 after the result was released, 0 after all handlers were dropped.
5. **Richer types.** A second platform used `routes : List({ method : [Get, Post], path : Str, handler : Request => Response })` as a value. `roc check` passed and glue generated all structs. A provided function that returned the unboxed handler record failed with "Host-visible functions must be boxed."
6. **Framework link.** Added `core-foundation-sys` and one call. `roc` failed with `ld64.lld: error: undefined symbol: _CFAbsoluteTimeGetCurrent`.
7. **Archive output.** Set `output: Archive` on `arm64mac`. `roc build --output=libapp.a` succeeded. `clang -Wl,-force_load,libapp.a -framework CoreFoundation` linked a binary that passed all loads.
