# Changelog

Notable changes to Kwurry are documented here.

## [0.4.1] - 2026-12-31

### Added

- Verified stable Ruby 4.1.0 CI coverage alongside Ruby 3.1–4.0, with a guard rejecting prerelease runtimes.
- Regression tests for data/options APIs and signature-driven keyword acceptance.
- Installed-gem smoke checks in every CI matrix job.

### Documentation

- Update development guidance for stable Ruby 4.1 and manual publishing.

## [0.4.0] - 2026-12-15

### Added

- Remaining `.parameters` and Ruby-style `.arity` for partial and curried Procs (#9), retaining named keyword/positional/rest/block metadata where Ruby can express it.
- Ruby 4.1.0-preview1 in CI alongside the Ruby 3.1–4.0 stable-version matrix.

- Independent `.partial(*args, **kwargs)` for Procs and Methods (#8). Binding always returns a callable; normal calls execute with native Ruby argument behavior.
- Composable partial/curried branches sharing original callable and first-wins bindings, including final invocation, rest arguments and block forwarding.

- Configurable positional thresholds and additional required keywords through `kwurry(arity = nil, keywords = nil)` (#7).
- Explicit deferred invocation with `kwurry(nil, [])`: nonempty calls bind arguments; an empty call executes after validation.

### Changed

- **Breaking:** Previously bound keyword arguments now retain their first supplied value across subsequent partial applications. Attempts to rebind them are silently ignored, including optional keywords and keywords captured by `**options`. Previously, the last supplied value won. ([#6](https://github.com/devpuppy/kwurry/pull/6))
- Unknown, previously unbound keywords continue to raise `ArgumentError` unless the original callable accepts arbitrary keywords.

### Fixed

- Preserve native positional-only Proc destructuring in partial and curried calls, including rest and trailing parameters. Empty keyword hashes are normalized to omitted keywords.
- Count required keywords as one arity group for ordinary Procs with mixed arguments.
- Load the core from the global extension entry points and support Method refinements in isolation.

### Documentation

- Add a 0.4.0 migration guide with before/after keyword binding behavior, guidance for replacing bindings, and the new `.partial` API.

- Explain positional-tail ambiguity, opaque C Method signatures, wrapper/VM reflection limits, accepted duplicate bound keywords, and target signature versus configured currying readiness.

- Use subtraction examples to demonstrate order-independent keyword partial application and permanent specialization.

### Tests

- Exercise explicit partials, normal invocation errors/leniency, defaults, rest/keyword arguments, branching, composition and all installation modes independently.
- Cover nested/trailing destructuring, empty keywords, strict lambda/Method calls, legacy keyword-hash forwarding, mutable captures and fully bound mode changes.

- Cover configuration, deferred execution, branching, validation and isolated installation modes on Ruby 3.1–4.0.
- Verify deferred defaults are evaluated on each execution and only the executing call's block is forwarded.
- Add regression coverage for repeated bindings, optional and keyword-rest arguments, `false` and `nil` values, and unknown-keyword validation.

[0.4.0]: https://github.com/devpuppy/kwurry/compare/27719295593c452ab2facd379ee06b2497baf2fe...v0.4.0

[0.4.1]: https://github.com/devpuppy/kwurry/compare/v0.4.0...v0.4.1
