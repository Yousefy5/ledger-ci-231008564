#!/usr/bin/env bash

target_dir="${1:-batches}"

maintainer_id="231008564"
high_value_limit=700

# Validate the target directory
if [[ ! -d "$target_dir" ]]; then
    echo "Error: Directory '$target_dir' does not exist." >&2
    exit 1
fi

# Find CSV files
csv_files=("$target_dir"/*.csv)

if [[ ! -f "${csv_files[0]}" ]]; then
    echo "Error: No CSV files found in '$target_dir'." >&2
    exit 1
fi

# Initialize totals
total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

# Initialize category arrays
declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

# Process every CSV file
for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        amount=${amount%$'\r'}
        ((total_tx += 1))
        cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((total_issues += 1))
            cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > high_value_limit )); then
            ((high_value_tx += 1))
        fi

    done < "$filepath"
done

# Print the main report
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo
echo "## Breakdown by Category"

# Print category breakdown in alphabetical order
for category in "${!cat_tx[@]}"; do
    approved=${cat_approved["$category"]:-0}
    issues=${cat_issues["$category"]:-0}

    if (( issues > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    printf -- "-%s: %s transactions ($%s approved, %s issues) [%s]\n" \
        "$category" "${cat_tx["$category"]}" "$approved" "$issues" "$label"

done | sort
echo
CARD_NUMBER=4111-2222-3333-4444