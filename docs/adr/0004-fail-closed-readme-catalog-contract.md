# ADR-0004: Fail-Closed `README.md` as Executable Tap Catalog Manifest

- **Status**: Accepted
- **Date**: 2026-09-16 (initial check); 2026-09-28 – 2027-01-02 (exact CommonMark & Ruby declaration hardening)
- **Commits**: `0b75ac1`, `3569330`, `89f63b9`, `bafd2a7`

## Context

In a personal Homebrew tap where formulae and casks come from multiple sources (manual additions, GoReleaser pushes, upstream sync scripts), `README.md` easily drifts out of sync with `Formula/` and `Casks/` — as demonstrated when `Formula/golang-cli.rb` (`86b1739`) lingered undocumented until removed in `89f63b9`.

Early naive grep-based catalog checks (`0b75ac1`) could be fooled by install examples in prose, fenced code blocks, HTML comments, prefix collisions (`demo` vs `demo-extra`), duplicate entries, or same-named Formula + Cask pairs (`oldwinter-greet`).

## Decision

1. **Treat `README.md` (`## Included Formulae` and `## Included Casks`) as a strictly reconciled manifest (`0b75ac1`, `3569330`)**:
   - Every `Formula/<name>.rb` must appear exactly once under `## Included Formulae` as ``- `oldwinter/tap/<name>`...``.
   - Every `Casks/<name>.rb` must appear exactly once under `## Included Casks` as ``- `--cask oldwinter/tap/<name>`...``.
   - Any stray, malformed, unclosed-backtick, duplicate, missing, or stale bullet inside those two sections fails closed with exit code `1` and empty stdout.
2. **Implement a dependency-free CommonMark §4.5 parser and Ruby declaration checker in `scripts/check-tap-catalog` (`bafd2a7`)**:
   - Keep `scripts/check-tap-catalog` a standalone Bash 3.2 + POSIX `awk` executable (`export LC_ALL=C`, `--root <dir>`, `CDPATH=''`, symlink-safe) so it works without Ruby or third-party Markdown parsers and can be copied into isolated fixture trees.
   - Ignore fenced code blocks (0–3 space indented ```` ``` ```` / `~~~` fences with matching closing length, while preventing inline triple-backtick spans from opening fences), HTML comments (`<!-- ... -->`), 4-space indented code blocks, and any subsection terminated by another ATX heading (`H1`–`H6`).
   - Validate `Formula/*.rb` and `Casks/*.rb` filenames and exact single class/cask declarations outside `=begin..=end`, verify top-level `scripts/*` readability and `#!` executability, and capture `find` directly so partial enumeration failures abort fatally.

## Consequences

- **Positive**: Adding, renaming, or removing any Formula or Cask cannot silently drift from `README.md` (`AGENTS.md:7`); `scripts/test-check-tap-catalog` locks 30+ CommonMark, filename, permission, and partial-`find` edge cases.
- **Negative / Tradeoffs**:
  - Any new content appended after `## Included Casks` in `README.md` that uses bullet lists **must** open a new ATX heading (e.g., `## Documentation`) so the catalog parser exits `## Included Casks` cleanly.
  - Filename and Ruby declaration checks overlap slightly with `scripts/check-tap-security`, intentionally preserved so `scripts/check-tap-catalog` remains independently runnable and fail-closed.
