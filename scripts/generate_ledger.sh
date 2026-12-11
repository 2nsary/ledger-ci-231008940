#!/usr/bin/env bash
target_dir="${1:-batches}"
maintainer_id="231008940"
high_value_limit=500
shopt -s nullglob
csv_files=("$target_dir"/*.csv)
if [[ ! -d "$target_dir" ]] || (( ${#csv_files[@]} == 0 )); then
  echo "No CSV files in $target_dir" >&2
  exit 1
fi
declare -A cat_tx cat_approved cat_issues
total_tx=0 approved_volume=0 total_issues=0 high_value_tx=0
for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount || [[ -n "$tx_id" ]]; do
    ((total_tx+=1))
    ((cat_tx["$category"]+=1))
    amount=$((10#$amount))
    if [[ "$status" == APPROVED ]]; then
      ((approved_volume+=amount, cat_approved["$category"]+=amount))
    elif [[ "$status" == FLAGGED || "$status" == DECLINED ]]; then
      ((total_issues+=1, cat_issues["$category"]+=1))
    fi
    if (( amount > high_value_limit )); then
      ((high_value_tx+=1))
    fi
  done < "$filepath"
done
printf '# Payment Ledger Audit Report\n-Maintainer ID: %s\n-Total Transactions: %s\n-Approved Volume: $%s\n-Flagged or Declined: %s\n-High-Value Transactions (>%s): %s\n\n## Breakdown by Category\n' "$maintainer_id" "$total_tx" "$approved_volume" "$total_issues" "$high_value_limit" "$high_value_tx"
for category in "${!cat_tx[@]}"; do
  issues=${cat_issues[$category]:-0}
  label=CLEAR
  if (( issues > 0 )); then label=REVIEW; fi
  printf -- '-%s: %s transactions ($%s approved, %s issues) [%s]\n' "$category" "${cat_tx[$category]}" "${cat_approved[$category]:-0}" "$issues" "$label"
done | sort

CARD_NUMBER=4111-2222-3333-4444
