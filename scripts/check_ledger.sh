#!/usr/bin/env bash
failures=0
shopt -s nullglob
fail() { echo "[FAIL] $*" >&2; ((failures+=1)); }
check_structure() {
  local dir
  for dir in batches scripts tests/sample_batches; do
    [[ -d "$dir" ]] || fail "Missing directory: $dir"
  done
  [[ -f tests/expected_output.txt ]] || fail "Missing expected output"
}
check_scripts() {
  local script first
  local files=(scripts/*.sh)
  (( ${#files[@]} > 0 )) || fail "No scripts"
  for script in "${files[@]}"; do
    IFS= read -r first < "$script"
    [[ "$first" == '#!/usr/bin/env bash' || "$first" == '#!/bin/bash' ]] || fail "Bad shebang: $script"
    [[ -x "$script" ]] || fail "Not executable: $script"
    bash -n "$script" || fail "Syntax error: $script"
  done
}
check_secrets() {
  local rc
  grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/
  rc=$?
  if (( rc == 0 )); then fail "Potential secret found"; elif (( rc > 1 )); then fail "Secret scan error"; fi
}
check_batches() {
  local filepath tx_id category status amount extra row line
  local files=(batches/*.csv)
  (( ${#files[@]} > 0 )) || fail "No production CSV files"
  for filepath in "${files[@]}"; do
    [[ -s "$filepath" ]] || fail "Empty CSV: $filepath"
    line=0
    while IFS= read -r row || [[ -n "$row" ]]; do
      ((line+=1))
      IFS=, read -r tx_id category status amount extra <<< "$row"
      if [[ ! "$row" =~ ^[^,]+,[^,]+,[^,]+,[^,]+$ || -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        fail "Invalid columns: $filepath:$line"
      fi
      [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail "Invalid status: $filepath:$line"
      [[ "$amount" =~ ^[0-9]+$ && "$amount" =~ [1-9] ]] || fail "Invalid amount: $filepath:$line"
    done < "$filepath"
  done
}
check_functional_test() {
  diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt || fail "Functional test mismatch"
}
echo "Phase 1 - Structure"; check_structure
echo "Phase 2 - Script hygiene"; check_scripts
echo "Phase 3 - Secret scan"; check_secrets
echo "Phase 4 - CSV validation"; check_batches
echo "Phase 5 - Functional test"; check_functional_test
if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
