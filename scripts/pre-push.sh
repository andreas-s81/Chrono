#!/bin/sh
# The git pre-push hook (`make install-hooks` installs it): runs the performance budgets, which CI does not measure,
# when the push updates a branch. A push of only tags, or only deletions, skips them.
#
# Git passes one line per pushed ref on stdin: <local ref> <local sha> <remote ref> <remote sha>.
# A deletion has an all-zero local sha.
while read -r _local_ref local_sha remote_ref _remote_sha; do
    case "$remote_ref" in
    refs/heads/*)
        case "$local_sha" in
        *[!0]*) exec make test-perf ;;
        esac
        ;;
    esac
done
exit 0
