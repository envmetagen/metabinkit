
num_failed=0
num_tests=0

function must_fail {
    local cmd="$*"
    local STATUS=PASSED
    local out
    if out=$(bash -c "$cmd" 2>&1); then
        STATUS=FAILED
        num_failed=$((num_failed + 1))
        echo "$out"
    fi
    num_tests=$((num_tests + 1))
    echo "$STATUS $cmd"
}

function must_succeed {
    local cmd="$*"
    local STATUS=PASSED
    local out
    if ! out=$(bash -c "$cmd" 2>&1); then
        STATUS=FAILED
        num_failed=$((num_failed + 1))
        echo "$out"
    fi
    num_tests=$((num_tests + 1))
    echo "$STATUS $cmd"
}
