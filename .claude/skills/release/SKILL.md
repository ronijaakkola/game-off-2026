---
name: release
description: Release bug fixes from main to itch.io by cherry-picking them onto the release branch. Runs only when the human types /release.
disable-model-invocation: true
---

# Release

A release is a commit on the `release` branch. Pushing there starts `deploy-web`, which checks and exports that commit and pushes it to itch.io (`docs/dev-flow.md`, Releasing). A fix reaches `release` as a PR of cherry-picks from `main`; the branch is never merged or fast-forwarded from `main`, because that would send everything else on `main` with it.

Merging into `release` puts a build in front of players and can't be taken back quietly. Do steps 1 to 4, show the human what you found, and open the PR only after they say yes to those exact commits. Merge only when they ask.

## 1. Pick the commits

```
git fetch origin main release
git log --format='%h %s' origin/release..origin/main
```

The human names the fixes to release. Take them from `main`, oldest first, and only commits already merged there. Skip any that `release` already has (`git cherry -v origin/release origin/main` marks those `-`).

## 2. Check they are green

```
gh run list --workflow deploy-web.yml --commit <full sha> --json status,conclusion,url
```

The run for each commit's push to `main` must have finished with `success`. While one is still running, wait for it with `gh run watch <id>`. When one failed, stop and say so.

## 3. Cherry-pick them

```
git switch -c fix-release/<short-name> origin/release
git cherry-pick -x <sha> ...
uv run tools/check.py load
```

A conflict means `release` and `main` have drifted: resolve it, and say which commit it was in. Push the branch and open a PR into `release`; its title follows Conventional Commits like any other, and its body lists the commits it picks.

## 4. Check what the build will send

```
grep -n custom_features export_presets.cfg
```

The first line is the Web preset. With `talo_dev` there, the release sends dev data; without it, live data, which can't be undone for the players it reaches (`docs/online.md`, When it's on). Tell the human which one this release is. Changing it is a PR of its own, not part of a release.

## 5. Merge it

Show the human the PR, the commits, dev or live data, and the version the build will have (the newest plain version tag on `release`, with the patch raised by the commits since). Once they agree, they merge with Squash and merge, or tell you to.

## 6. Watch it go out

```
gh run list --workflow deploy-web.yml --branch release --limit 1 --json databaseId,headSha,url
gh run watch <id> --exit-status
```

`headSha` must be the merge commit: a run for anything else is not this release.

When it passes, tell the human the version is on itch.io and that the build label on the main menu should read it. When it fails, the last build is still on itch.io: report the failing step, and after the fix is merged to `main`, pick it onto `release` the same way.
