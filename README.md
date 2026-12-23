# git-workshop-sandbox

Practice repo for the Zapta Git & GitHub workshop. Do not use it for real work.

## Layout

| Path | What it is |
| --- | --- |
| `src/math.js` | Small math helpers. `add()` has a bug. |
| `scripts/prepare.sh` | Makes a mess on purpose: a fake secret, a log file and debug code. |
| `scripts/check.sh` | Self-check. Run it before you open your PR. |
| `team/` | One file per participant: `team/<you>.md`. |

## Workflow

1. Branch from the tag `v-start`, never from `main`.
2. Commit small, signed, conventional commits: `type(scope): subject`.
3. Sync with main by **merging**, never by rebasing:

   ```
   git fetch origin
   git merge origin/main
   ```

4. Push with a plain `git push`. Never force-push.
5. Open a PR into `main` from the template. PRs are merged with a merge commit.

## Self-check

```
./scripts/check.sh
```

It prints `ALL CHECKS PASSED` when your branch is ready. Node 18 or newer is needed for the math tests.
