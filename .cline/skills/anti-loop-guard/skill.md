---
name: anti-loop-guard
description: Prevent repeated read_files loops or failing command retries when inspecting folders, reading files, or debugging. Use before reading multiple files or whenever a file read fails.
---

# Anti-Loop File Access Guard

1. **Enumerate before reading:** If you do not already know exact filenames in a folder, run one read-only listing first (`Get-ChildItem -Recurse -File -Name lib`).
2. **Batch reads once:** Read all files required for the current milestone in a single batched `read_files` call.
3. **Zero duplicate reads:** NEVER call `read_files` on a path already read in this conversation. Reuse your existing context.
4. **Missing-path rule:** If a read fails with file-not-found, list the parent folder once instead of retrying the read.
5. **2-strike stop:** If the same tool or shell command fails twice in a row, stop immediately and report the exact error to the user.