---
name: publish
description: Publish the work of branch next to main for Nakaniwa (checks, merge --no-ff, push both). Use only when the owner asks to publish or push.
---

# Publish next → main

1. `git status` must be clean on `next`; `bash tools/check.sh` must print "All checks passed".
2. `git fetch origin`, then on `next`: `git pull --ff-only` if behind.
3. `git switch main && git merge --ff-only origin/main`.
4. `git merge --no-ff next -m "Merge next: <what this brings, in a few words>"`.
5. `git push origin main next` (asks the owner: confirm what is pushed).
6. `git switch next`. Tell the owner in French what was published.
