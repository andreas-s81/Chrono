# Chrono

Read `CONSTRAINTS.md` before writing code. Never weaken it to make a change pass: fix the code, or add an
exception with an owner and an expiry, in its own commit.

- After edits: `make check-fast`. When a task is done: `make check-task`. Before committing: `make check-full`.
- Specs live in `spec/` (`SPEC-foundation.md` has the conventions and boundaries); plans live in `tasks/`.
- A PostToolUse hook (`.claude/settings.json`) runs `make check-fast` after every Edit or Write in this repo.
