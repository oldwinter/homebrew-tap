# shellcheck shell=bash
# Shared Bash 3.2 + 5.3 test helpers for scripts/test-*.

tap_test_init() {
  TEST_NAME="$1"
  # shellcheck disable=SC2034 # Consumed by sourcing test-* scripts.
  root="$(CDPATH='' cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd)"
}

fail() {
  printf '%s: %s\n' "${TEST_NAME:-test}" "$1" >&2
  exit 1
}

tap_cleanup() {
  if [[ -n "${tmp:-}" && -d "$tmp" ]]; then
    chmod -R u+rwx -- "$tmp" 2>/dev/null || true
    rm -rf -- "$tmp"
  fi
}

tap_make_tmpdir() {
  tmp="$(mktemp -d)"
  tmp="$(CDPATH='' cd -P -- "$tmp" >/dev/null && pwd)"
  trap tap_cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
}

# Usage: tap_expect_pass <label> -- <cmd> [args...]
tap_expect_pass() {
  local label="$1"
  shift
  if [[ $# -lt 2 || "$1" != "--" ]]; then
    fail "internal error: tap_expect_pass requires -- <cmd> for $label"
  fi
  shift
  if ! "$@" >"$tmp/out" 2>"$tmp/err"; then
    fail "$label should pass, got: $(cat "$tmp/err")"
  fi
}

# Usage: tap_expect_fail <label> [diag1 diag2 ...] -- <cmd> [args...]
# Asserts non-zero exit, empty stdout, and either non-empty stderr (when no
# diagnostics are supplied) or every diagnostic substring present in stderr.
tap_expect_fail() {
  local label="$1"
  shift
  local -a diags=()
  while [[ $# -gt 0 && "$1" != "--" ]]; do
    diags+=("$1")
    shift
  done
  if [[ $# -lt 2 || "$1" != "--" ]]; then
    fail "internal error: tap_expect_fail requires -- <cmd> for $label"
  fi
  shift
  if "$@" >"$tmp/out" 2>"$tmp/err"; then
    fail "$label should fail"
  fi
  if [[ -s "$tmp/out" ]]; then
    fail "$label should not write to stdout on failure"
  fi
  if [[ "${#diags[@]}" -eq 0 ]]; then
    if [[ ! -s "$tmp/err" ]]; then
      fail "$label should write diagnostic to stderr"
    fi
  else
    local diag
    for diag in "${diags[@]}"; do
      grep -Fq -- "$diag" "$tmp/err" \
        || fail "$label should report [$diag], got: $(cat "$tmp/err")"
    done
  fi
}

# Usage: tap_replace_in_file <file> <old_literal> <new_literal>
tap_replace_in_file() {
  local file="$1" old="$2" new="$3"
  OLD="$old" NEW="$new" awk '
    BEGIN { old = ENVIRON["OLD"]; new = ENVIRON["NEW"]; replaced = 0 }
    {
      if (!replaced) {
        idx = index($0, old)
        if (idx > 0) {
          $0 = substr($0, 1, idx - 1) new substr($0, idx + length(old))
          replaced = 1
        }
      }
      print
    }
    END { if (!replaced) exit 2 }
  ' "$file" >"$file.tmp" || fail "tap_replace_in_file target not found in $file: $old"
  mv "$file.tmp" "$file"
}

# Usage: tap_run_dual_bash <callback_fn>
# Runs callback as: <callback_fn> "default"
# and, when /bin/bash is executable, as: <callback_fn> "/bin/bash" /bin/bash
tap_run_dual_bash() {
  local fn="$1"
  "$fn" "default"
  if [[ -x /bin/bash ]]; then
    "$fn" "/bin/bash" /bin/bash
  fi
}

# Usage: tap_run_xpg_echo <runner_or_empty> <script> [args...]
# On Bash 3.2 (stock macOS /bin/bash), BASHOPTS is ignored; -O xpg_echo enables
# xpg_echo genuinely on both Bash 3.2 and Bash 5.x.
tap_run_xpg_echo() {
  local runner="$1" script="$2"
  shift 2
  if [[ -n "$runner" ]]; then
    "$runner" -O xpg_echo "$script" "$@"
  else
    env BASHOPTS=xpg_echo "$script" "$@"
  fi
}
