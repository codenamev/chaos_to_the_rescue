## [Unreleased]

## [0.1.0] - 2026-01-28

### Added
- Safe-by-default LLM-powered method generation via `ChaosRescue` mixin
- Support for both instance and class method generation
- Rails exception rescue suggestions with `chaos_suggest_fix`
- Method guidance and verification system with `chaos_guidance` and `verify_chaos`
- Comprehensive security features (secret redaction, opt-in behavior, allowlist controls)
- Configurable allowlist patterns and explicit method allowlists
- Auto-fix capability for incorrect method implementations
- Devcontainer setup for safe testing in isolated environment
- Support for multiple LLM providers via RubyLLM integration
- Disabled by default with multiple safety layers

### Changed
- Renamed `chaos_verify` to `verify_chaos` for better API consistency
