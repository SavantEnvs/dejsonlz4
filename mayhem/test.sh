#!/usr/bin/env bash
# Runs the pre-built normal-flags dejsonlz4 CLI (mayhem/build.sh) over known mozlz4 files and
# compares its output byte for byte to the expected plaintext; also checks that bad input is refused.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
cd "$SRC"
BIN="$SRC/mayhem/build/dejsonlz4-test"
T="$SRC/mayhem/tests"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
[ -x "$BIN" ] || { echo "missing $BIN (build.sh should have built it)" >&2; exit 2; }

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

pass=0; fail=0
ok() { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1" >&2; }

for n in literal match; do
  # file -> file
  if "$BIN" "$T/$n.mozlz4" "$OUT/$n.out" 2>/dev/null && cmp -s "$OUT/$n.out" "$T/$n.expected"; then ok; else bad "$n file output"; fi
  # stdin -> stdout
  if "$BIN" - < "$T/$n.mozlz4" 2>/dev/null > "$OUT/$n.stdout" && cmp -s "$OUT/$n.stdout" "$T/$n.expected"; then ok; else bad "$n stdin output"; fi
done

# bad magic is refused with a non-zero exit and no output
printf 'notmozlz4-and-long-enough' > "$OUT/bad"
if "$BIN" "$OUT/bad" "$OUT/bad.out" 2>/dev/null; then bad "bad magic accepted"; else ok; fi
[ ! -s "$OUT/bad.out" ] && ok || bad "bad magic produced output"

# corrupt block (match offset points before the start) is refused
printf 'mozLz40\0\x10\0\0\0\x15a\xff\xff' > "$OUT/corrupt"
if "$BIN" "$OUT/corrupt" "$OUT/corrupt.out" 2>/dev/null; then bad "corrupt block accepted"; else ok; fi

emit_ctrf "shell-golden" "$pass" "$fail" 0
