#!/bin/bash
# `make test-unit` for CI, with two safeguards against the hang seen on the hosted runner: the unit tests hung there
# for 30 minutes, 79 tests started and none of them finishing, the test process idle (nothing running, nothing to
# wake). It did not happen on a Mac, in 20 runs with the CPUs saturated.
#
# - The tests run one at a time (`--no-parallel`): it costs no time (the 14 s of ChronoFeaturesTests is one test), and
#   a hang then names the test that was running: the last "started" line with no result.
# - Past WATCHDOG_SECONDS the script prints a `sample` of the test process, kills it and fails the step.
set -u
limit="${WATCHDOG_SECONDS:-480}"

make test-unit TEST_FLAGS=--no-parallel &
make_pid=$!

(
    sleep "$limit"
    echo "::error::make test-unit ran longer than ${limit}s; sampling the test process, then stopping it"
    pid=$(pgrep -f swiftpm-testing | head -n 1)
    if [ -n "$pid" ]; then
        sample "$pid" 5 2>&1 | head -n 250
    else
        echo "no swiftpm-testing process found"
    fi
    pkill -f swiftpm-testing
    pkill -P "$make_pid"
) &
watchdog_pid=$!

wait "$make_pid"
status=$?
pkill -P "$watchdog_pid" 2>/dev/null # its sleep
kill "$watchdog_pid" 2>/dev/null
exit "$status"
