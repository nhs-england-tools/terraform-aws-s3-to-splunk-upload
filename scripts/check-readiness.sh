#!/bin/sh

# Checks the file-based items of the NHS England Public Repository Readiness
# Checklist (R01, R02, R05, R07, R08, R09, R13).
#
# Usage:
#   scripts/check-readiness.sh [repository-root]
#   scripts/check-readiness.sh --self-test
#
# Exit code is non-zero if any check fails.

set -eu

APPROVED_SPDX="MIT Apache-2.0 BSD-2-Clause BSD-3-Clause"

failures=0

pass() { printf 'PASS %s: %s\n' "$1" "$2"; }
fail() { printf 'FAIL %s: %s\n' "$1" "$2"; failures=$((failures + 1)); }

first_existing() {
  # Print the first argument that is an existing file.
  for candidate in "$@"; do
    if [ -f "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

detect_spdx() {
  # Best-effort SPDX detection from the licence text, without dependencies.
  if grep -qi 'Permission is hereby granted, free of charge' "$1"; then
    echo "MIT"
  elif grep -qi 'Apache License' "$1" && grep -qi 'Version 2\.0' "$1"; then
    echo "Apache-2.0"
  elif grep -qi 'Redistribution and use in source and binary forms' "$1"; then
    if grep -qi 'neither the name' "$1"; then
      echo "BSD-3-Clause"
    else
      echo "BSD-2-Clause"
    fi
  else
    echo "unknown"
  fi
}

check_repository() {
  root=$1
  failures=0

  # R01 CODEOWNERS
  codeowners=$(first_existing "$root/.github/CODEOWNERS" "$root/CODEOWNERS" "$root/docs/CODEOWNERS" || true)
  if [ -n "$codeowners" ]; then
    pass R01 "CODEOWNERS found at ${codeowners#"$root"/}"
  else
    fail R01 "no CODEOWNERS file in .github/, the repository root or docs/"
  fi

  # R02 review date
  if [ -n "$codeowners" ]; then
    review_lines=$(grep -c '^# Review-by: [0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}[[:space:]]*$' "$codeowners" || true)
    if [ "$review_lines" -ne 1 ]; then
      fail R02 "CODEOWNERS must contain exactly one '# Review-by: YYYY-MM-DD' line (found $review_lines)"
    else
      review_date=$(sed -n 's/^# Review-by: \([0-9-]\{10\}\)[[:space:]]*$/\1/p' "$codeowners")
      today=$(date -u +%Y-%m-%d)
      if [ "$(printf '%s' "$review_date" | tr -d -)" -lt "$(printf '%s' "$today" | tr -d -)" ]; then
        fail R02 "CODEOWNERS review date $review_date is in the past (today is $today UTC)"
      else
        pass R02 "CODEOWNERS review date $review_date"
      fi
    fi
  else
    fail R02 "no CODEOWNERS file to hold a review date"
  fi

  # R05 actions pinned to full commit SHAs with a version comment
  unpinned=""
  for dir in "$root/.github/workflows" "$root/.github/actions"; do
    [ -d "$dir" ] || continue
    for file in $(find "$dir" -type f \( -name '*.yml' -o -name '*.yaml' \) | sort); do
      bad=$(grep -nE '^[[:space:]]*(-[[:space:]]+)?uses:' "$file" \
        | grep -vE 'uses:[[:space:]]*["'\'']?(\./|docker://)' \
        | grep -vE 'uses:[[:space:]]*["'\'']?[^@[:space:]]+@[0-9a-f]{40}["'\'']?[[:space:]]+#[[:space:]]*[^[:space:]]+' \
        || true)
      if [ -n "$bad" ]; then
        unpinned="$unpinned$(printf '%s\n' "$bad" | sed "s|^|  ${file#"$root"/}:|")
"
      fi
    done
  done
  if [ -n "$unpinned" ]; then
    fail R05 "actions not pinned to a 40-character commit SHA with a '# <tag>' comment:"
    printf '%s' "$unpinned"
  else
    pass R05 "all third-party actions are pinned to commit SHAs"
  fi

  # R07 contributing guide
  contributing=$(first_existing "$root/CONTRIBUTING.md" "$root/.github/CONTRIBUTING.md" "$root/docs/CONTRIBUTING.md" || true)
  if [ -n "$contributing" ]; then
    pass R07 "CONTRIBUTING.md found at ${contributing#"$root"/}"
  else
    fail R07 "no CONTRIBUTING.md in the repository root, .github/ or docs/"
  fi

  # R08 security policy
  security=""
  for candidate in "$root/SECURITY.md" "$root/.github/SECURITY.md" "$root/docs/SECURITY.md"; do
    if [ -s "$candidate" ]; then
      security=$candidate
      break
    fi
  done
  if [ -n "$security" ]; then
    pass R08 "SECURITY.md found at ${security#"$root"/}"
  else
    fail R08 "no non-empty SECURITY.md in the repository root, .github/ or docs/"
  fi

  # R09 security policy content
  if [ -n "$security" ]; then
    missing=""
    for marker in "reporting a vulnerability" "cybersecurity@nhs.net" "ncsc" "general security enquiries"; do
      grep -qiF "$marker" "$security" || missing="$missing '$marker'"
    done
    if [ -n "$missing" ]; then
      fail R09 "SECURITY.md is missing:$missing"
    else
      pass R09 "SECURITY.md contains all required sections"
    fi
  else
    fail R09 "no SECURITY.md to check"
  fi

  # R13 approved licence
  licence=$(find "$root" -maxdepth 1 -type f \( -iname 'LICENSE*' -o -iname 'LICENCE*' \) | sort | head -n 1)
  if [ -z "$licence" ]; then
    fail R13 "no LICENSE or LICENCE file in the repository root"
  else
    spdx=$(detect_spdx "$licence")
    case " $APPROVED_SPDX " in
      *" $spdx "*) pass R13 "${licence#"$root"/} detected as $spdx" ;;
      *) fail R13 "${licence#"$root"/} is not one of the approved licences ($APPROVED_SPDX)" ;;
    esac
  fi

  if [ "$failures" -gt 0 ]; then
    printf '\n%s readiness check(s) failed.\n' "$failures"
    return 1
  fi
  printf '\nAll file-based readiness checks passed.\n'
  return 0
}

self_test() {
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT INT TERM
  result=0

  # A repository with every file-based check broken.
  broken="$tmp/broken"
  mkdir -p "$broken/.github/workflows"
  printf '# Review-by: 2000-01-01\n* @org/team\n' > "$broken/.github/CODEOWNERS"
  printf 'jobs:\n  a:\n    steps:\n      - uses: actions/checkout@v4\n' > "$broken/.github/workflows/ci.yaml"
  printf '# Security\n' > "$broken/.github/SECURITY.md"
  printf 'All rights reserved.\n' > "$broken/LICENSE"
  if output=$(check_repository "$broken"); then
    echo "SELF-TEST FAIL: broken fixture passed"
    result=1
  fi
  for id in R02 R05 R07 R09 R13; do
    if ! printf '%s\n' "$output" | grep -q "^FAIL $id:"; then
      echo "SELF-TEST FAIL: broken fixture did not report $id"
      result=1
    fi
  done

  # An empty repository.
  empty="$tmp/empty"
  mkdir -p "$empty"
  output=$(check_repository "$empty" || true)
  for id in R01 R02 R07 R08 R09 R13; do
    if ! printf '%s\n' "$output" | grep -q "^FAIL $id:"; then
      echo "SELF-TEST FAIL: empty fixture did not report $id"
      result=1
    fi
  done

  # A repository that meets every file-based check.
  good="$tmp/good"
  mkdir -p "$good/.github/workflows" "$good/docs"
  printf '# Review-by: 9999-12-31\n* @org/team\n' > "$good/.github/CODEOWNERS"
  printf 'jobs:\n  a:\n    steps:\n      - uses: actions/checkout@%s # v4.1.7\n      - uses: ./.github/actions/local\n' \
    "0123456789abcdef0123456789abcdef01234567" > "$good/.github/workflows/ci.yaml"
  printf '# Contributing\n' > "$good/docs/CONTRIBUTING.md"
  printf '## Reporting a vulnerability\ncybersecurity@nhs.net\nNCSC\n## General Security Enquiries\n' > "$good/.github/SECURITY.md"
  printf 'MIT License\n\nPermission is hereby granted, free of charge, to any person\n' > "$good/LICENCE.md"
  if ! output=$(check_repository "$good"); then
    printf '%s\n' "$output"
    echo "SELF-TEST FAIL: compliant fixture failed"
    result=1
  fi

  if [ "$result" -eq 0 ]; then
    echo "Self-test passed."
  fi
  return "$result"
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
else
  check_repository "${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
fi
