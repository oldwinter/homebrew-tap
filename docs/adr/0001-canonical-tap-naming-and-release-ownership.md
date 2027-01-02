# ADR-0001: Canonical Tap Naming (`oldwinter/tap`) and Multi-Origin Release Automation Boundaries

- **Status**: Accepted
- **Date**: 2026-02-15 (naming); 2026-03-08 – 2026-11-09 (ownership boundaries); 2027-01-02 (automated anti-regression guard)
- **Commits**: `c7ced31`, `b2e3ed1`, `4e7fa17`, `17d8efc`, `ab23240`, `aded531`, `0ce9cd4`, `89f63b9`, `f37afb0`, `54075fe`, `bafd2a7`

## Context

Homebrew resolves short tap names (`brew tap <owner>/<repo>`) by automatically prepending `homebrew-` to the repository name on GitHub. When this tap launched on 2026-02-15 (`c7ced31`), it lived at `oldwinter/homebrew`, which broke the short command and forced an explicit URL workaround (`b2e3ed1`), followed by an intermediate `oldwinter/homebrew-homebrew` experiment (`4e7fa17`).

As the tap grew beyond demo scripts to distribute external projects (`all-cli`, `nekong`, `vorssaint`), different upstream repositories introduced distinct release mechanisms: GoReleaser direct pushes, upstream shell release scripts, and mirrored binary assets for a private/non-public release repository. Without clear ownership boundaries, manual edits in this repo get overwritten by upstream bots or drift out of sync with upstream release pipelines.

## Decision

1. **Standardize on `oldwinter/homebrew-tap` (`oldwinter/tap`)**: Rename the repository and all package URLs/commands to `oldwinter/homebrew-tap` (`17d8efc`) so users run `brew tap oldwinter/tap` and `brew install oldwinter/tap/<pkg>`.
2. **Partition package ownership across four explicit release boundaries** (documented in `AGENTS.md`, symlinked by `CLAUDE.md`, `0ce9cd4`):
   - **External bot-pushed (`Formula/all-cli.rb`)**: Generated and pushed directly to `main` by GoReleaser from `oldwinter/all-cli` (`ab23240` .. `54075fe`, 95 commits). Never hand-edit version, SHA-256, or template structure in this repo.
   - **Upstream script-synced (`Formula/vorssaint.rb`)**: Currently HEAD-only (`f37afb0`); owned by `scripts/release-formula.sh <tag>` in `oldwinter/vorssaint-cli` once the first tagged release ships.
   - **Split source/release hosting (`Casks/nekong.rb`)**: Upstream homepage is `oldwinter/nekong`, while public DMG artifacts and `nekong-v*` release tags are mirrored on `oldwinter/homebrew-tap` (`aded531`), enforced statically against regression to `oldwinter/nekong/releases/` (`scripts/check-tap-security`).
   - **Repo-local (`Formula/oldwinter-hello.rb`, `Formula/oldwinter-greet.rb`, `Casks/oldwinter-greet.rb`)**: Built directly from `scripts/oldwinter-*` and tags in this repository.
3. **Guard against legacy tap-name regressions**: Enforce `OBSOLETE_TAP_PATTERNS` in `scripts/check-tap-security` (`bafd2a7`) and assert `--help` in `scripts/test-hello-cli` (`89f63b9`) so legacy tap names cannot re-enter active user-facing files. Remove orphaned, unreferenced formulae (e.g., `Formula/golang-cli.rb`, added in `86b1739` and pruned in `89f63b9`).

## Consequences

- **Positive**: Clean short tap UX (`brew tap oldwinter/tap`); zero merge conflicts with GoReleaser auto-commits; public downloads work reliably for `nekong` without requiring credentials to upstream repos.
- **Negative / Tradeoffs**:
  - GoReleaser commits bypass PR review and are validated reactively on `push` to `main`, and upstream template quirks (such as redundant `version` or `"#{bin}/all-cli"` in `Formula/all-cli.rb`) cannot be fixed locally.
  - Sharing one repository's git tag namespace across `oldwinter-hello`, `oldwinter-greet`, and `nekong` requires prefixed tags and scoped `livecheck` regexes (see ADR-0002).
  - Historical rename strings are intentionally exempt from obsolete-reference scanning inside `docs/` so ADRs and archaeology documents can cite past names accurately.
