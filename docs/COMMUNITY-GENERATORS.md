# Community generators: proposed design

Status: design proposal, not an implemented extension API.

Wallpr currently registers built-in samplers in `WallpaperGeneration` and renders them through a shared CPU/Metal pipeline. Those Swift types are internal and change with the application; compiling arbitrary third-party Swift into the app would expose unstable APIs and execute code with the app's permissions.

## Proposed first version

Use a declarative, versioned generator package, rather than loading native executable code. A package would contain a manifest with a reverse-domain generator identifier, name, author, package version, minimum host API version, license and an explicit list of assets; a parameter schema; and a graph of approved rendering operations. The graph should express coordinates, seeded noise, arithmetic, color ramps, masks and compositing. Wallpr validates the graph, resource paths, parameter ranges, dimensions and complexity before installation, and evaluates it using the same CPU and Metal semantics. No file, network, process or shader access is exposed to a package. A local package installer and a preview with author and permissions would let users review a package before enabling it.

The host provides deterministic seeded randomness, artwork coordinates, palette, time-independent parameters and rendering context. A generator returns a color or palette position and optional bounded lighting values. The host retains responsibility for framing, editing, effects, color management, previews, export and cancellation. Define numerical precision and an acceptable CPU/GPU tolerance, and provide conformance fixtures so that authors can check both implementations.

Saved compositions need the stable generator identifier, package version, schema version, seed and validated parameter values. Missing or disabled generators must remain recoverable: show a clear unavailable state, preserve their opaque data without rewriting it, and offer reinstall or a previously rendered preview. Package upgrades must declare deterministic migrations; keep old versions available until existing compositions have been migrated explicitly. Backups must state whether they contain packages and assets, and should include the versions needed to reopen designs.

## Developer experience and rollout

1. Extract and document a host-owned generator contract from existing samplers; keep the API internal while it evolves.
2. Define a small graph schema and implement one reference interpreter and validator. Port one built-in generator as a proof of concept.
3. Add a command-line validator, sample package, deterministic fixtures, performance limits and readable errors. Compare preview/export and CPU/Metal output.
4. Add installation, removal, missing-package recovery and archive migration tests, then invite a small group of authors to test the format.
5. Consider a curated directory only after package identity, updates, moderation and provenance have been designed. Distribution and trust decisions remain with the user.

Limits must cover graph size, recursion (prefer none), image dimensions, asset bytes, memory, execution time and cancellation. Untrusted packages must never run arbitrary Metal, Swift, shell commands or scripts in the main app. More expressive native extensions would need a separate process, a stable IPC protocol, sandboxing and a separate security review; they are outside the first version.
