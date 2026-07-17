#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/fetch_transcript.sh"

pass=0
fail=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    echo "PASS: $desc"
    pass=$((pass+1))
  else
    echo "FAIL: $desc (expected '$expected', got '$actual')"
    fail=$((fail+1))
  fi
}

assert_eq "raw ID passthrough" "abc123" "$(extract_transcript_id "abc123")"
assert_eq "URL with :: separator" "xyz789" "$(extract_transcript_id "https://app.fireflies.ai/view/Team-Sync::xyz789")"
assert_eq "URL with dashes and :: separator" "a1b2-c3d4" "$(extract_transcript_id "https://app.fireflies.ai/view/Weekly-Sales-Call-2026-07-17::a1b2-c3d4")"

echo ""
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
