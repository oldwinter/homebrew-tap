# ADR-0003: Zero-Dependency Offline Supply-Chain and DSL Guardrails via Ruby Stdlib `Ripper`

- **Status**: Accepted
- **Date**: 2027-01-02
- **Commits**: `fe02c7c`, `cb4d768`, `c68a391`, `aded531`, `c75277a`, `bafd2a7`, Wave 4 consolidation (`scripts/lib/tap-ast.rb`)

## Context

Early commits exposed recurring tap failure modes: placeholder checksums (`sha256 "REPLACE_ME"` in `fe02c7c`, fixed in `cb4d768`), private release asset URLs (`c68a391`, fixed in `aded531`), invalid cross-type `conflicts_with` stanzas (`c75277a`), legacy tap-name drift (`4e7fa17`), and line-based regex test checks vulnerable to comment spoofing (`#` comments or `=begin..=end`).

Running `brew audit --strict` in CI on both Linux and macOS is slow, requires installing/bootstrapping Homebrew's full RuboCop gem bundle and tapped directory state, and cannot enforce tap-specific supply-chain policies (such as GitHub Actions SHA pinning, `persist-credentials: false`, secret scanning across `docs/` and `scripts/`, or `nekong` public-release hosting).

## Decision

1. **Use Ruby stdlib `Ripper` (`Ripper.sexp`) for offline static AST verification (`bafd2a7`)**:
   - Implement `scripts/check-tap-security` using only Ruby standard library modules (`ripper`, `yaml`, `optparse`, `pathname`, `set`) with zero third-party gems and zero network calls.
   - Extract shared Ripper AST traversal helpers into `scripts/lib/tap-ast.rb` (Wave 4) so `scripts/check-tap-security` and `scripts/lib/check-caveats.rb` share one parser instead of maintaining three divergent AST implementations.
2. **Enforce six policy domains in a single non-fail-fast pass**:
   - Formula supply-chain & DSL integrity (HTTPS, pinned URLs, strict 64-hex SHA-256, OS/arch URL consistency, `license` before `head`, no `eval`/backticks/unsafe `system` — including inside `livecheck` blocks).
   - Cask supply-chain & Homebrew 7.x DSL integrity (`#{version}` interpolation resolution, `depends_on :macos` & stanza order, `zap` before `caveats`, narrow `zap` paths, scoped `livecheck`, no `postflight`/`installer script:`/recursive `sudo: true`/execution calls).
   - Cross-artifact Formula/Cask SHA-256 parity on shared URLs.
   - GitHub Actions workflow hardening (valid YAML, no `pull_request_target`, explicit read-only top-level and job-level `permissions`, positive `timeout-minutes`, 40-char SHA pinning, `persist-credentials: false`, no untrusted `github.event.*` in `run:`).
   - Obsolete tap reference guard (`README.md`, `Formula/`, `Casks/`, non-test `scripts/`).
   - Offline secret scanning across `README.md`, `AGENTS.md`, `Formula/`, `Casks/`, `scripts/`, `.github/`, and `docs/` (including dotfiles).
3. **Preserve Ruby 2.6 through 4.x compatibility (Wave 4)**:
   - Avoid Ruby 2.7+ methods (`Array#filter_map`) in `tap-ast.rb` and `check-tap-security` so the validator runs cleanly with zero warnings on stock macOS `/usr/bin/ruby` (`2.6.10`) as well as modern Ruby (`3.x` / `4.1.0`).
   - Never embed static high-entropy or secret-like literals in `scripts/test-check-tap-security`; construct all synthetic secret fixtures dynamically at runtime using low-entropy placeholders.

## Consequences

- **Positive**: Validates the entire repository offline in ~0.09s with zero gems, zero network access, and zero comment-spoofing blind spots; catches AST/DSL/workflow/secret regressions identically on Linux and macOS.
- **Negative / Tradeoffs**:
  - Static AST analysis does not execute full Homebrew Ruby evaluation or upstream RuboCop cops; `brew audit --strict` and `brew style` remain valuable local complements (`AGENTS.md:8`).
  - Ruby 4.x defaults to Prism internally while retaining `Ripper` in stdlib; future Ruby major versions should continue to be tested against `Ripper.sexp` node tags.
