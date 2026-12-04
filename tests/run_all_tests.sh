#!/usr/bin/env bash
set -u

PATH2SCRIPT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

overall_failed=0

for suite in \
    "$PATH2SCRIPT/taxonkit_children/run_tests.sh" \
    "$PATH2SCRIPT/metabinkit_blast_tests.sh" \
    "$PATH2SCRIPT/metabin_tests.sh"
do
    echo "===================================================="
    echo "Running: $suite"
    echo "===================================================="
    if ! bash "$suite"; then
        overall_failed=$((overall_failed + 1))
    fi
done

echo "===================================================="
if [ "$overall_failed" -eq 0 ]; then
    echo "ALL TEST SUITES PASSED."
    exit 0
else
    echo "FAILED TEST SUITES: $overall_failed"
    exit 1
fi
