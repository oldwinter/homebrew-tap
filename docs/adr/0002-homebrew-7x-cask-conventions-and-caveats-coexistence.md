# ADR-0002: Homebrew 7.x Cask Conventions, Scoped `livecheck`, and Caveats-Only Coexistence

- **Status**: Accepted
- **Date**: 2026-09-16 (initial caveats/conflicts); 2027-01-02 (Homebrew 7.x remediation & stanza alignment)
- **Commits**: `fe02c7c`, `c68a391`, `aded531`, `b4d2b2b`, `c75277a`, `bafd2a7`, Wave 4 `Casks/nekong.rb` stanza-order fix

## Context

`oldwinter/homebrew-tap` ships both dual-packaged CLI software (`oldwinter-greet` as Formula + Cask, `fe02c7c`) and an unnotarized macOS Electron desktop application (`nekong`, `c68a391`). In `c75277a`, cross-type `conflicts_with cask:` and `conflicts_with formula:` stanzas were added to prevent binary collisions on `bin/oldwinter-greet`.

Under Homebrew 7.x (`7.0.26` verified locally):
- `Cask::DSL::ConflictsWith::VALID_KEYS` permits only `[:cask]` (`cask/dsl/conflicts_with.rb`); `conflicts_with formula:` raises `Cask::CaskInvalidError` at load time inside `Cask::CaskLoader`.
- `Formula.conflicts_with(..., cask:)` accepts `cask:` as a documented no-op (`formula.rb`) and triggers an `IndexError` inside `RuboCop::Cop::FormulaAudit::Conflicts` during `brew audit --strict`.
- `Cask::DSL#url` deprecates the `verified:` parameter (`cask/dsl/source.rb`).
- `Homebrew/OSDependsOn` requires `depends_on :macos` for macOS-only casks (`app`, `.dmg`), and `RuboCop::Cask::StanzaOrder` requires `zap` before `caveats` and alphabetical sorting among sibling `depends_on` stanzas (`arch` before `macos`).
- `Cask::CaskLoader.load` rejects raw file paths in favor of tapped cask names (`FromPathLoader` is required for direct file inspection).

## Decision

1. **Caveats-only Formula/Cask coexistence (`bafd2a7`)**:
   - Remove `conflicts_with cask:` from `Formula/oldwinter-greet.rb` and `conflicts_with formula:` from `Casks/oldwinter-greet.rb`.
   - Designate the Formula as the default CLI path and instruct users to uninstall before switching via `caveats` (matching Homebrew 7.x `cask/artifact/symlinked.rb`, which skips linking when a conflicting formula binary exists).
   - Statically forbid cross-type `conflicts_with` across all formulae and casks in `scripts/check-tap-security`, and lock exact `oldwinter-greet` caveats copy via `scripts/test-greet-conflicts` + `scripts/lib/check-caveats.rb`.
   - Require identical SHA-256 digests whenever a Formula and Cask share a source archive URL (`validate_cross_artifacts`).
2. **Homebrew 7.x Cask DSL conventions (`bafd2a7`, Wave 4)**:
   - Require `depends_on :macos` (or `depends_on macos:`) on every macOS-only cask (`app`, `pkg`, `.dmg`, etc.).
   - Enforce alphabetical `depends_on` stanza order (`depends_on arch: :arm64` before `depends_on :macos` in `Casks/nekong.rb`) and `zap` before `caveats` in `scripts/check-tap-security`.
   - Omit deprecated `verified:` parameters on mirrored URLs (`Casks/nekong.rb`).
   - Require scoped `livecheck` regexes on every cask sharing `oldwinter/homebrew-tap`'s release/tag namespace (`/^nekong-v?(\d+(?:\.\d+)+)$/i` for `nekong`, `/^v?(\d+(?:\.\d+)+)$/i` for `oldwinter-greet`).
3. **Explicit post-install & Gatekeeper UX caveats (`b4d2b2b`, `bafd2a7`)**:
   - Never use `postflight`, `system_command`, or `xattr` quarantine-stripping hooks in casks.
   - Guide users of unnotarized apps (`Casks/nekong.rb`) through `open -a Nekong`, onboarding steps, and macOS `System Settings > Privacy & Security > Open Anyway` (with `Control-click Nekong.app and choose Open` fallback), locked via AST assertions in `scripts/test-nekong-caveats`.

## Consequences

- **Positive**: Both casks load cleanly in Homebrew `7.0.26` `Cask::CaskLoader::FromPathLoader`, pass offline strict `Cask::Audit` with zero errors, and pass `brew style` with zero offenses. Cask supply-chain hooks (`postflight`, `sudo: true`, `installer script:`) remain strictly forbidden.
- **Negative / Tradeoffs**:
  - Without runtime cross-type conflict enforcement in Homebrew itself, a user who installs both `oldwinter-greet` variants still relies on Homebrew's binary-link skip warning and caveats text.
  - Because `Formula/oldwinter-greet.rb` and `Formula/oldwinter-hello.rb` do not yet declare `livecheck` blocks and share `v*` tags, future repo-local releases should adopt prefixed tags (documented in `docs/architecture/ARCHAEOLOGY.md` §7).
