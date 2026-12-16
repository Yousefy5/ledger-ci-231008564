#!/usr/bin/env bash

failures=0

# Phase 1: Structure
check_structure() {
    local path

    echo "Phase 1: Checking project structure..."

    local required_paths=(
        "batches"
        "scripts"
        "tests/sample_batches"
        "tests/expected_output.txt"
    )

    for path in "${required_paths[@]}"; do
        if [[ "$path" == *.txt ]]; then
            if [[ ! -f "$path" ]]; then
                echo "FAIL: Missing file: $path"
                failures=$((failures + 1))
            fi
        else
            if [[ ! -d "$path" ]]; then
                echo "FAIL: Missing directory: $path"
                failures=$((failures + 1))
            fi
        fi
    done
}

# Phase 2: Script Hygiene and Syntax
check_scripts() {
    local script
    local first_line
    local scripts=("scripts/"*.sh)

    echo "Phase 2: Checking scripts..."

    if [[ ! -f "${scripts[0]}" ]]; then
        echo "FAIL: No shell scripts found."
        failures=$((failures + 1))
        return
    fi

    for script in "${scripts[@]}"; do

        IFS= read -r first_line < "$script"

        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "FAIL: Invalid shebang in $script"
            failures=$((failures + 1))
        fi

        if [[ ! -x "$script" ]]; then
            echo "FAIL: $script is not executable."
            failures=$((failures + 1))
        fi

        if ! bash -n "$script"; then
            echo "FAIL: Syntax error in $script"
            failures=$((failures + 1))
        fi

    done
}

# Phase 3: Secret Scan
check_secrets() {
    echo "Phase 3: Scanning for secrets..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then

        echo "FAIL: Potential secrets detected."
        failures=$((failures + 1))
    else
        echo "Secret scan passed."
    fi
}

# Phase 4: CSV Schema Validation
check_batches() {
    local filepath
    local tx_id
    local category
    local status
    local amount
    local extra
    local row_number
    local batch_files=("batches/"*.csv)

    echo "Phase 4: Validating CSV batches..."

    if [[ ! -f "${batch_files[0]}" ]]; then
        echo "FAIL: No CSV files found in batches/."
        failures=$((failures + 1))
        return
    fi

    for filepath in "${batch_files[@]}"; do

        if [[ ! -s "$filepath" ]]; then
            echo "FAIL: Empty CSV file: $filepath"
            failures=$((failures + 1))
            continue
        fi

        row_number=0

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do

            row_number=$((row_number + 1))

            # Remove Windows carriage return if present
            extra=${extra%$'\r'}
            amount=${amount%$'\r'}

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL: Invalid column count or empty field in $filepath (row $row_number)"
                failures=$((failures + 1))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL: Invalid status in $filepath (row $row_number)"
                failures=$((failures + 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "FAIL: Invalid amount in $filepath (row $row_number)"
                failures=$((failures + 1))
            fi

        done < "$filepath"

    done
}

# Phase 5: Automated Functional Test
check_functional_test() {
    echo "Phase 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "Functional test passed."
    else
        echo "FAIL: Generated report does not match expected output."
        failures=$((failures + 1))
    fi
}

# Run all five phases
check_structure
check_scripts
check_secrets
check_batches
check_functional_test

# Final result
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
