# Changelog

Notable changes to Kwurry are documented here.

## [0.4.0] - Unreleased

### Changed

- **Breaking:** Previously bound keyword arguments now retain their first supplied value across subsequent partial applications. Attempts to rebind them are silently ignored, including optional keywords and keywords captured by `**options`. Previously, the last supplied value won. ([#6](https://github.com/devpuppy/kwurry/pull/6))
- Unknown, previously unbound keywords continue to raise `ArgumentError` unless the original callable accepts arbitrary keywords.

### Documentation

- Use subtraction examples to demonstrate order-independent keyword partial application and permanent specialization.

### Tests

- Add regression coverage for repeated bindings, optional and keyword-rest arguments, `false` and `nil` values, and unknown-keyword validation.

[0.4.0]: https://github.com/devpuppy/kwurry/compare/27719295593c452ab2facd379ee06b2497baf2fe...master
