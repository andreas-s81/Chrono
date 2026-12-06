#!/bin/bash
# `make test-unit` for CI, with a watchdog. A run takes about two minutes; one hung for 30 (the main thread stuck in
# an AppKit render, every @MainActor test queued behind it). Past WATCHDOG_SECONDS this prints a `sample` of the
# test process, so the log says where it hangs, kills it and fails the step.
set -u
limit="${WATCHDOG_SECONDS:-480}"

make test-unit &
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
