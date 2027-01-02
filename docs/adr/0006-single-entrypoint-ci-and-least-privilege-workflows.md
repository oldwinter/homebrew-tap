# ADR-0006: Single-Entrypoint Auto-Discovering Test Contract and Least-Privilege Cross-OS CI

- **Status**: Accepted
- **Date**: 2026-09-30 (initial `test-all` + CI); 2027-01-02 (cross-OS matrix & workflow hardening)
- **Commits**: `89f63b9`, `bafd2a7`, Wave 4 `scripts/test-all` & `scripts/test-symlink-roots` refinements

## Context

As test scripts multiplied (`test-check-tap-catalog`, `test-check-tap-security`, `test-greet-conflicts`, `test-greet-json`, `test-hello-cli`, `test-nekong-caveats`, `test-symlink-roots`), manually wiring each new test into `.github/workflows/ci.yml` risked leaving checks unexecuted in CI or diverging between local verification and CI. Meanwhile, the initial CI workflow (`89f63b9`) ran only on `ubuntu-latest` without macOS coverage, explicit least-privilege `permissions`, concurrency cancellation, timeouts, or SHA-pinned actions.

## Decision

1. **Unify local and CI verification behind `scripts/test-all` (`89f63b9`, `bafd2a7`, Wave 4)**:
   - `.github/workflows/ci.yml` delegates all verification to a single command: `scripts/test-all`.
   - `scripts/test-all` automatically syntax-checks `scripts/*`, `scripts/lib/*.sh`, `scripts/lib/*.rb`, `Formula/*.rb`, and `Casks/*.rb` (checking Bash scripts under both `bash -n` and `/bin/bash -n`), runs `shellcheck -x -P SCRIPTDIR -S warning` when installed, executes `check-tap-catalog` and `check-tap-security`, and auto-discovers/runs every `scripts/test-*` script (excluding `test-all`).
   - Optimize `scripts/test-symlink-roots` (Wave 4) so heavy fixture suites (`test-check-tap-catalog`, `test-check-tap-security`) exercise the deepest chained symlink (`space dir -> relative -> symlinked repo`) once instead of repeating full 40-fixture runs multiple times, while verifying all 4 symlink modes + >40-hop loop rejection + clean working tree on fast scripts and validators.
2. **Enforce least-privilege cross-OS CI and self-policing workflow checks (`bafd2a7`, Wave 4)**:
   - Run `matrix.os: [ubuntu-latest, macos-latest]` with `fail-fast: false`, `timeout-minutes: 10`, top-level `permissions: { contents: read }`, PR-only concurrency cancellation, and `actions/checkout` pinned to a 40-char commit SHA with `persist-credentials: false`.
   - Self-police `.github/workflows/*.{yml,yaml}` inside `scripts/check-tap-security` on every local and CI run (including job-level `permissions:` checks added in Wave 4).

## Consequences

- **Positive**: Exact local/CI parity (`AGENTS.md:8`, `README.md:41`); zero-config onboarding for new `scripts/test-*` suites; ~31–32s end-to-end wall time across both Bash 3.2 and Bash 5.3; workflow regressions (unpinned actions, write permissions, `pull_request_target`, `run:` script injection) fail locally before push.
- **Negative / Tradeoffs**:
  - `shellcheck` remains fail-open in `scripts/test-all` when absent from `PATH` so minimal local environments can still run functional tests.
  - CI relies on runner-provided `bash`, `ruby`, and `python3` without invoking `brew audit --strict` or `brew style`, keeping CI fast and network-free at the cost of requiring manual local Homebrew audits before shipping complex DSL changes.
