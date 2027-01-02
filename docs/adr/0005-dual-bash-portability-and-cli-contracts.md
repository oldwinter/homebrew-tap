# ADR-0005: Dual-Bash (3.2 + 5.3) Portability, Pure-Bash JSON Escaping, and Symlink-Safe Root Resolution

- **Status**: Accepted
- **Date**: 2026-09-28 (JSON escaping & Bash 3.2 fix); 2026-09-30 (CLI & symlink contracts); 2027-01-02 (dual-runner & helper consolidation)
- **Commits**: `d3da4e1`, `0d3c371`, `89f63b9`, `bafd2a7`, Wave 4 consolidation (`scripts/lib/test-helpers.sh`)

## Context

macOS ships Apple's GPLv2 `/bin/bash` `3.2.57` by default, while Linux runners (`ubuntu-latest`) and Homebrew-equipped macOS machines run GNU Bash `5.x` (`5.3.20` locally). Both tap-shipped CLIs (`scripts/oldwinter-greet`, `scripts/oldwinter-hello`) and all repository verification scripts must execute identically across both generations without external runtime dependencies.

Real production bugs surfaced across these environments:
- **JSON injection & Bash 3.2 signed-byte UTF-8 mangling (`d3da4e1`)**: `oldwinter-greet --json` initially interpolated user input verbatim; after adding C0 escaping, Bash 3.2's `printf '%d' "'é"` returned signed `-61` (unlike Bash 5.x's `233`), mangling UTF-8 characters into `\uffffffffffffffc3` until guarded with `((code >= 0 && code < 32))`.
- **End-of-options handling (`0d3c371`, `89f63b9`)**: `--json -- -Ada` and `-- --version` needed explicit `--` termination.
- **`xpg_echo` escape corruption (`bafd2a7`, Wave 4)**: Using `echo` corrupts backslashes and truncates `\c` when `xpg_echo` is enabled. Moreover, `BASHOPTS=xpg_echo` (introduced in Bash 4.1) is silently ignored by Bash 3.2; explicit `-O xpg_echo` is required to genuinely test Bash 3.2.
- **Symlink & environment pitfalls (`89f63b9`, `bafd2a7`, Wave 4)**: Scripts invoked through Homebrew or user symlinks must resolve canonical repo roots across relative multi-hop, space-containing, and dash-prefixed paths while resisting `CDPATH` hijacking and aborting on >40-hop symlink loops (without swallowing `return 1` inside nested `$(...)` substitutions).

## Decision

1. **Keep published CLIs 100% pure-Bash 3.2 standalone scripts**:
   - `scripts/oldwinter-greet` and `scripts/oldwinter-hello` use zero external commands, zero sourced libraries (since Homebrew `bin.install` installs each file standalone), `printf` instead of `echo`, `--` end-of-options handling, and `((code >= 0 && code < 32))` for UTF-8-safe C0 JSON escaping.
2. **Restrict all repository Bash scripts to the Bash 3.2 + 5.3 intersection**:
   - Forbid Bash 4+ constructs (`declare -A`, `mapfile`/`readarray`, `${var^}`, `local -n`, `shopt -s globstar`, `[[ -v ]]`, unguarded empty array expansion under `set -u`).
   - Enforce syntax checks under **both** `bash -n` and `/bin/bash -n` inside `scripts/test-all` (Wave 4), and lint all scripts (including `scripts/lib/test-helpers.sh`) with `shellcheck -x -P SCRIPTDIR -S warning`.
3. **Centralize test harness primitives in `scripts/lib/test-helpers.sh` (Wave 4)**:
   - Share `tap_test_init`, `fail`, `tap_make_tmpdir` (with `chmod -R u+rwx` + `EXIT`/`INT`/`TERM` traps), `tap_expect_pass`, `tap_expect_fail`, `tap_replace_in_file`, `tap_run_dual_bash`, and `tap_run_xpg_echo` (passing `-O xpg_echo` on explicit bash runners so Bash 3.2 truly enables `xpg_echo`).
   - Keep `scripts/test-all` and `scripts/check-tap-catalog` self-contained so isolated fixture copies work cleanly, while checking symlink loops at top-level (never swallowing loop errors inside nested command substitutions) and locking symlink + loop behavior in `scripts/test-symlink-roots`.

## Consequences

- **Positive**: Every CLI, validator, and test script runs identically on stock macOS Bash 3.2 and GNU Bash 5.3 with zero ShellCheck diagnostics; `test-greet-json` validates pure-Bash JSON round-tripping against Python's stdlib `json.loads`.
- **Negative / Tradeoffs**:
  - Every `scripts/test-*` script retains an 11-line symlink-dereferencing bootstrap before sourcing `scripts/lib/test-helpers.sh` because `${BASH_SOURCE[0]}` must be canonicalized before locating `lib/`.
  - Pure-Bash character-by-character JSON escaping is intentionally simple for short CLI greeting strings rather than high-throughput JSON serialization.
