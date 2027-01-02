# Repository Archaeology & Architecture Map: `oldwinter/homebrew-tap`

> **Snapshot**: Verified against commit `bafd2a7` + Wave 4 architectural de-entropy refactor (`119/token-maxx-w4-arch-homebrewtap`), tested locally on Homebrew `7.0.26`, macOS `/bin/bash` `3.2.57`, Homebrew `bash` `5.3.20`, macOS `/usr/bin/ruby` `2.6.10`, Homebrew `ruby` `4.1.0`, and `shellcheck` `0.12.0`.

This document maps every Formula, Cask, CLI script, validator, shared library, test harness, and CI workflow in `oldwinter/homebrew-tap`, records how the repository evolved across git history, and surfaces stale or drifted packages for human review without unilaterally removing user-facing packages.

---

## 1. System Topology

```mermaid
flowchart LR
  subgraph Upstream["Upstream Release Producers"]
    ALL["oldwinter/all-cli\n(GoReleaser direct push)"]
    VOR["oldwinter/vorssaint-cli\n(scripts/release-formula.sh)"]
    NEK["oldwinter/nekong\n(source repo; DMG mirrored here)"]
  end

  subgraph Tap["oldwinter/homebrew-tap (oldwinter/tap)"]
    F["Formula/*.rb\n(4 formulae)"]
    C["Casks/*.rb\n(2 casks)"]
    CLI["Published Standalone CLIs\nscripts/oldwinter-greet\nscripts/oldwinter-hello"]
    README["README.md\n(Included Formulae / Casks manifest)"]

    subgraph Guardrails["Offline Validators & Shared Libs"]
      CAT["scripts/check-tap-catalog\n(Bash + awk CommonMark parser)"]
      SEC["scripts/check-tap-security\n(Ruby Ripper + YAML validator)"]
      AST["scripts/lib/tap-ast.rb\n(Shared Ripper AST module)"]
      CAV["scripts/lib/check-caveats.rb\n(Shared caveats/conflict CLI)"]
      HLP["scripts/lib/test-helpers.sh\n(Shared Bash 3.2+ test lib)"]
    end

    subgraph Harness["Contract & Regression Suite"]
      ALLT["scripts/test-all"]
      TESTS["7x scripts/test-*\n(catalog, security, conflicts,\ngreet-json, hello-cli,\nnekong-caveats, symlink-roots)"]
    end
  end

  subgraph CI["GitHub Actions (.github/workflows/ci.yml)"]
    MTX["matrix: ubuntu-latest, macos-latest\ncontents: read | SHA-pinned checkout"]
  end

  ALL -->|auto-commit to main| F
  VOR -.->|future stable release| F
  NEK -.->|nekong-v* GitHub Releases| C
  CLI -->|installed by Formula & Cask| F
  CLI -->|installed by Cask| C

  SEC --> AST
  CAV --> AST
  TESTS --> HLP
  TESTS --> CAV
  ALLT --> CAT
  ALLT --> SEC
  ALLT --> TESTS
  CAT --> README
  CAT --> F
  CAT --> C
  SEC --> F
  SEC --> C
  SEC --> CI
  MTX --> ALLT
```

---

## 2. Package Inventory

### 2.1 Formulae (`Formula/*.rb`)

| Formula | Class | Version / Head | License | Source & Checksum Mechanism | Installed Binary | Release-Automation Boundary | Homebrew 7.x Status |
|---|---|---|---|---|---|---|---|
| `Formula/all-cli.rb` | `AllCli` | `0.1.0` (explicit `version` + scanned from URLs); no `head` | None declared | 4 prebuilt release tarballs (`darwin`/`linux` × `amd64`/`arm64`) under `on_macos` / `on_linux` + `Hardware::CPU.*`, 4 distinct SHA-256s, 4× `define_method(:install)` | `bin/all-cli` | **External automated (GoReleaser)**: `oldwinter/all-cli` pushes `Brew formula update for all-cli ...` directly to `main` (95 commits from `ab23240` on 2026-02-24 through `54075fe` on 2026-12-27). Do not hand-edit (`AGENTS.md:5`). | Loads via `Formulary::FromPathLoader`. Upstream GoReleaser template triggers `brew audit --strict` notices on redundant `version` (`L8`) and `"#{bin}/all-cli"` (`L47`). |
| `Formula/oldwinter-greet.rb` | `OldwinterGreet` | `0.2.0` (tag `v0.2.0`, 2026-02-15); `head` on `main` | `MIT` | Repo tag tarball `archive/refs/tags/v0.2.0.tar.gz` + SHA-256 (`8be22cb4...`, identical to `Casks/oldwinter-greet.rb`) | `bin/oldwinter-greet` (`scripts/oldwinter-greet`) | **Repo-local**: sourced from this repository's `v0.2.0` tag / `main`. | Loads via `Formulary::FromPathLoader`; **0 `brew style` offenses**. |
| `Formula/oldwinter-hello.rb` | `OldwinterHello` | `0.1.0` (tag `v0.1.0`, 2026-02-15); `head` on `main` | `MIT` | Repo tag tarball `archive/refs/tags/v0.1.0.tar.gz` + SHA-256 (`3165d3b0...`) | `bin/oldwinter-hello` (`scripts/oldwinter-hello`) | **Repo-local**: tap-validation demo sourced from this repository's `v0.1.0` tag / `main`. | Loads via `Formulary::FromPathLoader`; **0 `brew style` offenses**. |
| `Formula/vorssaint.rb` | `Vorssaint` | `HEAD`-only (no stable `url`/`sha256`) | `GPL-3.0-or-later` | `head "https://github.com/oldwinter/vorssaint-cli.git", branch: "master"`; `depends_on xcode: ["16.0", :build]`, `depends_on macos: :sonoma`; builds via `swift build -c release --disable-sandbox` | `bin/vorssaint` | **Upstream-owned**: `scripts/release-formula.sh <tag>` in `oldwinter/vorssaint-cli` will replace this file with a pinned binary formula upon first release (`AGENTS.md:6`, commit `f37afb0`). | Loads via `Formulary::FromPathLoader`; **0 `brew style` offenses**. |

### 2.2 Casks (`Casks/*.rb`)

| Cask | Token | Version | Source & Checksum Mechanism | `livecheck` | Platform & Artifacts | `zap` & `caveats` | Release-Automation Boundary | Homebrew 7.x Status |
|---|---|---|---|---|---|---|---|---|
| `Casks/nekong.rb` | `nekong` | `0.1.0` (tag `nekong-v0.1.0`, 2026-03-08) | DMG mirrored on **this tap repo's GitHub Releases**: `oldwinter/homebrew-tap/releases/download/nekong-v#{version}/Nekong-#{version}-arm64.dmg` + SHA-256 (`1b00b291...`). Homepage is `oldwinter/nekong`. | `url :url`, `regex(/^nekong-v?(\d+(?:\.\d+)+)$/i)`, `strategy :github_releases` | `depends_on arch: :arm64`, `depends_on :macos`, `app "Nekong.app"` | `zap trash:` `~/Library/Application Support/Nekong` & `~/Library/Logs/Nekong` (precedes `caveats`). `caveats` prints `open -a Nekong`, onboarding steps, and unnotarized Gatekeeper UI instructions. | **Split / repo-local release hosting**: upstream app repo is `oldwinter/nekong`, but public DMG release assets live in `oldwinter/homebrew-tap` (commit `aded531`; regression-locked by `scripts/check-tap-security`). | Loads via `Cask::CaskLoader::FromPathLoader`; `Cask::Audit` (offline strict) = `errors: []`; **0 `brew style` offenses** (after fixing `depends_on` stanza order in this branch). |
| `Casks/oldwinter-greet.rb` | `oldwinter-greet` | `0.2.0` (tag `v0.2.0`, 2026-02-15) | Repo tag tarball `archive/refs/tags/v#{version}.tar.gz` + SHA-256 (`8be22cb4...`, parity-checked with `Formula/oldwinter-greet.rb`) | `url :url`, `regex(/^v?(\d+(?:\.\d+)+)$/i)`, `strategy :git` | `binary "homebrew-tap-#{version}/scripts/oldwinter-greet"` | No `zap`. `caveats` names formula as default CLI path and warns both install the same binary (no `conflicts_with formula:`). | **Repo-local**: sourced from this repository's `v0.2.0` tag. | Loads via `Cask::CaskLoader::FromPathLoader`; `Cask::Audit` (offline strict) = `errors: []`; **0 `brew style` offenses**. |

---

## 3. Scripts, Shared Libraries & Test Harnesses (`scripts/`)

### 3.1 Published Standalone CLIs (Installed into Homebrew `bin/`)

These two scripts are installed directly by Homebrew and **must remain 100% self-contained with zero external runtime file dependencies or forks**:

- `scripts/oldwinter-greet` (Bash 3.2+, 92 lines): Greeting CLI (`VERSION="0.2.0"`) with `--json`, `--version`/`-v`, `--help`/`-h`, `--` end-of-options, pure-Bash `json_escape` handling quotes, backslashes, C0 control chars (`0 <= code < 32`, preserving UTF-8 under Bash 3.2's signed-byte `printf '%d' "'${ch}"`), and `printf`-only output immune to `xpg_echo`.
- `scripts/oldwinter-hello` (Bash 3.2+, 49 lines): Tap-validation demo CLI (`VERSION="0.1.0"`) with `--version`/`-v`, `--help`/`-h`, `--` end-of-options, and `printf`-only output.

### 3.2 Validators & Entrypoint

- `scripts/test-all` (Bash 3.2+, 61 lines, standalone): Single repository contract entrypoint executed locally and by CI. Resolves canonical repo root through symlinks, syntax-checks all top-level `scripts/*`, `scripts/lib/*.sh`, and `scripts/lib/*.rb` (`ruby -c` for Ruby; `bash -n` plus `/bin/bash -n` when executable for Bash), syntax-checks `Formula/*.rb` and `Casks/*.rb`, runs `shellcheck -x -P SCRIPTDIR -S warning` when `shellcheck` is installed, runs `check-tap-catalog` and `check-tap-security`, and auto-discovers/executes every `scripts/test-*` script.
- `scripts/check-tap-catalog` (Bash 3.2+ & POSIX `awk`, 368 lines, standalone): Enforces `LC_ALL=C`, verifies top-level `scripts/` readability and `#!` executability, validates `Formula/*.rb` (`class <CamelCase> < Formula`) and `Casks/*.rb` (`cask "<token>" do`) filenames and single declarations outside `=begin..=end`, and parses `README.md`'s `## Included Formulae` and `## Included Casks` sections with a CommonMark §4.5 state machine (0–3 space fences, HTML comments, 4-space indents, ATX subheadings, duplicate/missing/stale/invalid bullet checks).
- `scripts/check-tap-security` (Ruby 2.6 / 3.x / 4.x stdlib, 930 lines): Offline supply-chain, Homebrew DSL, CI workflow, obsolete-tap-ref, and secret-leak validator delegating Ripper AST primitives to `scripts/lib/tap-ast.rb`.

### 3.3 Shared Internal Libraries (`scripts/lib/`)

Introduced in Wave 4 de-entropy to eliminate copy-pasted Ripper AST parsers and duplicated test harness boilerplate:

- `scripts/lib/tap-ast.rb` (Ruby 2.6–4.x, 214 lines): Single source of truth for `Ripper.sexp` AST helpers (`parse`, `extract_string`, `extract_symbol`, `extract_arg_list`, `extract_hash_pairs`, `extract_array_strings`, `node_line`, `extract_const_name`, `call_name_and_args`, `call_receiver_node`, `collect_strings`, `collect_identifiers`). Uses `.map { ... }.compact` instead of Ruby 2.7+ `filter_map` for stock macOS `/usr/bin/ruby` (2.6.10) compatibility.
- `scripts/lib/check-caveats.rb` (Ruby 2.6–4.x, 81 lines): Shared caveats and `conflicts_with` AST checker built on `TapAST`, handling `def caveats`, `caveats "..."`, `caveats("...")`, `caveats do ... end`, keyword `conflicts_with`, parenthesized calls, and hash-rocket syntax.
- `scripts/lib/test-helpers.sh` (Bash 3.2+, 119 lines): Shared test utilities (`tap_test_init`, `fail`, `tap_make_tmpdir` with `chmod -R u+rwx` + `EXIT`/`INT`/`TERM` cleanup, `tap_expect_pass`, `tap_expect_fail`, `tap_replace_in_file`, `tap_run_dual_bash`, and `tap_run_xpg_echo` using `-O xpg_echo` on explicit bash runners so Bash 3.2 genuinely enables `xpg_echo`).

### 3.4 Regression & Contract Test Suite (`scripts/test-*`)

| Test Script | Scope & Invariants Locked |
|---|---|
| `scripts/test-check-tap-catalog` | Live tap, CLI flags, `CDPATH` hijacking, dash-prefixed root, symlinked `Formula/`, duplicate/missing/stale/wrong-section/invalid/unclosed-backtick/prefix-collision listings, CommonMark fences/H3/4-space indent/HTML comments, Ruby declaration edge cases, script permissions (incl. 1-line EOF & `0000`), and partial `find` failures. |
| `scripts/test-check-tap-security` | Live tap & CLI flags plus 45+ fixture tests covering Formula/Cask URL/SHA-256/DSL/execution/ordering/cross-artifact rules, nested `sudo: true`, parenthesized calls & `#{homepage}` interpolation, Formula `livecheck` execution checks, `depends_on` ordering, obsolete tap refs, dynamically constructed synthetic secrets (including `docs/`), and GitHub Actions workflow hardening (including job-level permissions). |
| `scripts/test-greet-conflicts` | Verifies `Formula/oldwinter-greet.rb` and `Casks/oldwinter-greet.rb` guide switching via `caveats` and forbid `conflicts_with cask:` / `conflicts_with formula:` (including parenthesized & hash-rocket forms and comment spoofing). |
| `scripts/test-greet-json` | Dual-runner (`default` + `/bin/bash`) CLI contract, genuine `xpg_echo` resistance (plain + `--json`), `--` end-of-options (`-- -Ada`, `-- --version`), Python stdlib `json.loads` round-trip over 14 cases (quotes, escapes, C0 controls `0x01..0x1f`, UTF-8 `Renée 林`, injection payload), and 10 invalid-option cases. |
| `scripts/test-hello-cli` | Dual-runner (`default` + `/bin/bash`) CLI contract for `scripts/oldwinter-hello`, `--` end-of-options, obsolete tap ref guard, genuine `xpg_echo` resistance, and 5 invalid-option cases. |
| `scripts/test-nekong-caveats` | Verifies `Casks/nekong.rb` caveats contain `open -a Nekong`, onboarding steps (`Language`, `Provider`, `First workspace`), and macOS Gatekeeper UI guidance (`Privacy & Security`, `Open Anyway`, `Control-click Nekong.app and choose Open`). |
| `scripts/test-symlink-roots` | Invokes validators and tests through absolute, relative multi-hop, chained space-dir, `./-name`, and true leading-dash `bash -- "-$name"` symlinks; tests >40-hop symlink-loop failure (via 1-hop symlink + self-looping `readlink` shim); tests symlinked `test-all` in an isolated fixture; asserts zero files are created or modified inside `$root`. |

---

## 4. Ripper Static Security Validator Architecture (`scripts/check-tap-security`)

`TapSecurityValidator#validate!` runs 6 non-fail-fast phases and aggregates all diagnostics:

1. **Formulas (`Formula/*.rb`)**: Filename grammar & exact single `class <PascalCase> < Formula`; required `desc`, `homepage`, `install`/`define_method(:install)`, `test do`, and `url` or `head`; `https://`-only, no embedded credentials, no `/releases/latest`; strict 64-char lowercase hex SHA-256 (banning `:no_check`, `REPLACE_ME`, all-zeros, empty-file digest, URL/SHA count mismatch, and cross-arch duplicate digests); `license` before `head`; no `version :latest`; version/URL match and `on_macos`/`on_linux`/`Hardware::CPU.{intel?,arm?}` OS/arch URL consistency; ban `conflicts_with cask:`; ban backticks/`%x`, dangerous Ruby execution (`eval`, `*_eval`, `exec`, `spawn`, `popen`, `Open3.*`, `IO.popen`, including inside `livecheck`), and shell-pipe/downloader `system` calls.
2. **Casks (`Casks/*.rb`)**: Two-pass Ripper walk (`find_cask_version` captures `version` literal so `#{version}` resolves in URLs/paths); exact single `cask "<name>" do`; required `version`, `url`, `sha256`, `name`, `desc`, `homepage`, and installable artifact; no `version :latest` or `:no_check`; multi-arch `arch`/`sha256` parity and uniqueness; `depends_on :macos` required for macOS-only artifacts or `.dmg`/`.pkg` URLs; alphabetical `depends_on` stanza order (matching Homebrew 7.x `Cask/StanzaOrder`); `zap` before `caveats`; scoped `livecheck` regex required for casks sharing `oldwinter/homebrew-tap` tags; block `oldwinter/nekong/releases/` regression; verify GitHub source archive `binary` prefix; ban `conflicts_with formula:`, backticks/`%x`, execution calls (`system`, `system_command`, `eval`, etc.), lifecycle hooks (`preflight`, `postflight`, `uninstall_*`), `installer script:`, recursive `sudo: true`, and overly broad `zap` paths.
3. **Cross-Artifact Parity**: Whenever `Formula/<name>.rb` and `Casks/<name>.rb` share a resolved URL, their sorted unique valid SHA-256 sets must match.
4. **GitHub Actions Workflows (`.github/workflows/*.{yml,yaml}`)**: Valid YAML mapping; ban `pull_request_target`; require explicit read-only top-level `permissions` and forbid write escalations at both top-level and job-level; require positive integer `timeout-minutes`; require 40-char SHA pinning on third-party `uses:` (exempting `./` and `docker://`); require `persist-credentials: false` on `actions/checkout`; ban untrusted `github.event.*`/`head_ref`/`actor` expressions inside `run:`.
5. **Obsolete Tap Reference Guard**: Scans `README.md`, `Formula/**`, `Casks/**`, and non-`test-*` `scripts/**` (excluding `check-tap-security` itself and intentionally excluding `docs/` so historical ADRs can cite the rename) against legacy `oldwinter/homebrew` and `oldwinter/homebrew-homebrew` strings.
6. **Offline Secret Scan**: Scans `README.md`, `AGENTS.md`, and recursively (including dotfiles via `File::FNM_DOTMATCH`) across `Formula/`, `Casks/`, `scripts/`, `.github/`, and `docs/` for GitHub tokens, AWS access keys, private key headers, Slack tokens, API secret keys, and URL-embedded credentials (skipping NUL-byte binaries and invalid UTF-8).

---

## 5. CI Workflow Map (`.github/workflows/ci.yml`)

- **Triggers**: `push` (`branches: [main]`), `pull_request`, `workflow_dispatch`.
- **Permissions**: Top-level `contents: read` (no job-level escalation).
- **Concurrency**: `${{ github.workflow }}-${{ github.ref }}`, `cancel-in-progress: ${{ github.event_name == 'pull_request' }}`.
- **Matrix**: `fail-fast: false`, `os: [ubuntu-latest, macos-latest]`, `timeout-minutes: 10`.
- **Steps**:
  1. `actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4.4.0` with `persist-credentials: false`.
  2. `scripts/test-all`.
- **Verification Boundary**: CI intentionally runs zero-network, zero-gem offline checks via `scripts/test-all`. Real `brew audit --strict` and `brew style` remain manual local checks (`AGENTS.md:8`), while GoReleaser commits to `Formula/all-cli.rb` push directly to `main` and are validated reactively on `push`.

---

## 6. Historical Evolution Timeline

| Date | Commit(s) | Milestone |
|---|---|---|
| 2026-02-15 | `c7ced31`, `b2e3ed1`, `be0cfc7` | Initial tap (`oldwinter/homebrew`), `Formula/oldwinter-hello.rb`, `scripts/oldwinter-hello`, tag `v0.1.0`. |
| 2026-02-15 | `fe02c7c`, `cb4d768` | Added `scripts/oldwinter-greet` + dual `Formula/oldwinter-greet.rb` & `Casks/oldwinter-greet.rb`, tag `v0.2.0` (fixed initial `REPLACE_ME` placeholder). |
| 2026-02-15 | `4e7fa17`, `17d8efc` | Attempted `homebrew-homebrew`, then settled on canonical `oldwinter/homebrew-tap` (`brew tap oldwinter/tap`). |
| 2026-02-16 | `86b1739` | Added `Formula/golang-cli.rb` (later removed as orphaned in `89f63b9`). |
| 2026-02-24 – 2026-12-27 | `ab23240` .. `54075fe` | 95 automated GoReleaser commits updating `Formula/all-cli.rb` from `v0.0.0-1` to `v0.1.0`. |
| 2026-03-08 | `c68a391`, `aded531` | Added `Casks/nekong.rb` (`nekong-v0.1.0`) and immediately moved DMG URL from private `oldwinter/nekong` releases to public `oldwinter/homebrew-tap` releases. |
| 2026-09-16 | `0b75ac1`, `b4d2b2b`, `c75277a` | Introduced README catalog sync (`check-tap-catalog`), Nekong post-install caveats (`test-nekong-caveats`), and `oldwinter-greet` conflict declarations (`test-greet-conflicts`). |
| 2026-09-26 | `0ce9cd4` | Added `AGENTS.md` (and `CLAUDE.md -> AGENTS.md` symlink) documenting release automation boundaries. |
| 2026-09-28 – 2026-09-30 | `3569330`, `d3da4e1`, `0d3c371`, `89f63b9` | Hardened catalog checks, added pure-Bash 3.2 UTF-8-safe JSON escaping and `--` handling to `oldwinter-greet`, removed orphaned `Formula/golang-cli.rb`, added `test-all`, `test-hello-cli`, `test-symlink-roots`, and initial Ubuntu CI. |
| 2026-11-09 | `f37afb0` (PR #24) | Added HEAD-only Swift `Formula/vorssaint.rb` awaiting upstream release script. |
| 2027-01-02 | `bafd2a7` (PR #25) | Comprehensive security & Homebrew 7.x hardening: introduced `check-tap-security` (Ripper AST, workflow, secret, obsolete-ref checks), removed broken cross-type `conflicts_with`, upgraded `check-tap-catalog` to CommonMark §4.5, expanded CI to Ubuntu + macOS with SHA-pinned checkout and read-only permissions. |
| 2027-01-02 | Wave 4 branch (`119/token-maxx-w4-arch-homebrewtap`) | Consolidated Ripper AST (`scripts/lib/tap-ast.rb`), caveats checker (`scripts/lib/check-caveats.rb`), and Bash 3.2+ test helpers (`scripts/lib/test-helpers.sh`); fixed `Casks/nekong.rb` `depends_on` order (0 `brew style` offenses), Ruby 2.6 compatibility, nested `sudo: true` / AST / workflow-permission bugs, Bash 3.2 `-O xpg_echo`, and symlink-loop swallowing; added architecture docs and 6 commit-cited ADRs. |

---

## 7. Stale, Drifted, or Human-Decision Items (Flagged for Review — Not Unilaterally Deleted)

No user-facing Formula or Cask was deleted during this audit. The following items require an explicit maintainer decision:

1. **Actionable Release Drift — `oldwinter-greet` (`v0.2.0`) and `oldwinter-hello` (`v0.1.0`)**:
   - **Evidence**: `Formula/oldwinter-greet.rb:4` and `Casks/oldwinter-greet.rb:5` pin tag `v0.2.0` (`fe02c7c`, 2026-02-15), whose `scripts/oldwinter-greet` lacks JSON escaping (`d3da4e1`), `--json --` handling (`0d3c371`), and `xpg_echo` safety (`bafd2a7`). Likewise, `Formula/oldwinter-hello.rb:4` pins tag `v0.1.0` (`b2e3ed1`, 2026-02-15), whose `scripts/oldwinter-hello` still prints legacy help text and lacks `--` handling (`89f63b9`). Meanwhile `main` still declares `VERSION="0.2.0"` and `VERSION="0.1.0"`. Because Casks do not support `--HEAD`, `brew install --cask oldwinter/tap/oldwinter-greet` always installs the unescaped script.
   - **Decision needed**: Cut bumped, package-scoped tags (e.g., `oldwinter-greet-v0.2.1` / `oldwinter-hello-v0.1.1`) and update checksums, or deprecate/retire the demo packages.

2. **Demo & Dual-Packaging Overhead — `oldwinter-hello` and `Casks/oldwinter-greet.rb`**:
   - **Evidence**: `README.md:13,23` explicitly classifies `oldwinter-hello` as a tap-validation demo. `oldwinter-greet` ships the identical 92-line Bash script as both a Formula and a Cask (`README.md:32` advises preferring the Formula), requiring cross-artifact SHA-256 parity and caveats-only conflict guidance because Homebrew 7.x forbids cross-type `conflicts_with`.
   - **Decision needed**: Confirm whether to keep both demo utilities indefinitely as tap contract specimens or mark `Casks/oldwinter-greet.rb` / `oldwinter-hello` deprecated via Homebrew `deprecate!`.

3. **Shared Tag Namespace & Missing Formula `livecheck`**:
   - **Evidence**: `Formula/oldwinter-hello.rb` and `Formula/oldwinter-greet.rb` lack `livecheck` blocks despite sharing `oldwinter/homebrew-tap`'s git tag namespace (`v0.1.0`, `v0.2.0`, `nekong-v0.1.0`), and `Casks/oldwinter-greet.rb:12` matches any `v*` tag (`/^v?(\d+(?:\.\d+)+)$/i`). A future `v0.3.0` tag for `oldwinter-hello` would falsely match `oldwinter-greet`.
   - **Decision needed**: Adopt prefixed tags (`<pkg>-v<semver>`) like `nekong-v0.1.0` for any future repo-local releases and add scoped `livecheck` blocks to both formulae.

4. **Pre-First-Release HEAD-Only Formula — `Formula/vorssaint.rb`**:
   - **Evidence**: Added 2026-11-09 (`f37afb0`), still has no stable `url`/`sha256` (`brew install oldwinter/tap/vorssaint` fails without `--HEAD`), requires full Xcode 16.0 + macOS Sonoma + offline SwiftPM build (`--disable-sandbox`). Its header comment (`Formula/vorssaint.rb:4,10`) refers to `oldwinter/tap/vorssaint.rb` and `scripts/release-formula.sh <tag>` without noting that the release script resides in upstream `oldwinter/vorssaint-cli`.
   - **Decision needed**: Cut the first upstream release in `oldwinter/vorssaint-cli` and sync the pinned binary formula, or confirm HEAD-only status remains intentional.

5. **Mirrored, Unnotarized, Arm64-Only Cask — `Casks/nekong.rb`**:
   - **Evidence**: Pinned at `0.1.0` since 2026-03-08 (`c68a391`), Apple Silicon (`arm64`) only, unnotarized (requires Gatekeeper bypass), with DMG manually mirrored on `oldwinter/homebrew-tap` Releases (`nekong-v0.1.0`). `README.md:29` omits the arm64-only and unnotarized notes, and `AGENTS.md` omits `nekong`'s split release-hosting boundary.
   - **Decision needed**: Confirm whether `nekong` is still actively distributed via this tap and whether notarization or universal/Intel builds are planned.

6. **Upstream GoReleaser Audit Notices — `Formula/all-cli.rb`**:
   - **Evidence**: Homebrew `7.0.26` `brew audit --strict` flags redundant `version "0.1.0"` (`L8`) and `"#{bin}/all-cli"` (`L47`), and the formula omits `license`. Per `AGENTS.md:5`, `Formula/all-cli.rb` must not be edited locally.
   - **Decision needed**: Optionally update `.goreleaser.yaml` in upstream `oldwinter/all-cli` to add `license` and `bin/"all-cli"` in the test template.

7. **Optional CI Hardening — Live `brew style` & Pinned `shellcheck`**:
   - **Evidence**: `scripts/test-all` skips `shellcheck` if absent from `PATH` (fail-open), and `.github/workflows/ci.yml` does not run `brew style` or `CaskLoader` on `macos-latest`.
   - **Decision needed**: Decide whether to keep CI minimal/fast (~30s offline) or add a `macos-latest` `brew style` / `CaskLoader` verification step and require `shellcheck` in CI.
