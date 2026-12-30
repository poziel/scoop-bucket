# Working in this bucket

- Check the current branch and working tree, then run `git pull --ff-only` before editing. The scheduled updater can advance the default branch. Preserve unrelated local changes.
- Use the `git-commit` skill for local commits. Review the staged diff and recent history. Follow Conventional Commits with one logical change per commit, a lowercase imperative description and no final period. For workflow changes, use `ops`.
- Commit and push only when requested. If the remote advances, reconcile the changes and retest before pushing. Never force-push over automated updates.

## Automated releases

- Keep the Update bucket workflow on a four-hour schedule at minute 17 UTC. Preserve manual dispatch.
- Verify all downloads and manifest changes before publishing. Create one commit per updated app and push the commits together. Skip publication when nothing changed.
- Automated release commits use the app’s display name, a literal semicolon and both versions. For example, `HatchZip; update from 0.2.0 to 0.2.1`. Use the package identifier when no shortcut is defined.
