---
name: release
description: Release a commit of main to itch.io by tagging it with a version. Runs only when the human types /release.
disable-model-invocation: true
---

# Release

A release is a version tag on a commit of `main`. The tag starts `deploy-web`, which checks and exports that commit and pushes it to itch.io (`docs/dev-flow.md`, Releasing). Nothing in the repo changes, so there is no PR and no file to bump.

Tagging puts a build in front of players and can't be taken back quietly. Do steps 1 to 4, show the human what you found, and tag only after they say yes to that exact version and commit.

## 1. Pick the commit

```
git fetch origin main --tags
git log -1 --format='%h %s' origin/main
```

Release the tip of `origin/main` unless the human names another commit. It must be on `main`; the deploy refuses anything else.

## 2. Check it is green

```
gh run list --workflow deploy-web.yml --commit <full sha> --json status,conclusion,url
```

The run for the push to `main` must have finished with `success`. While it is still running, wait for it with `gh run watch <id>`. When it failed, stop and say so: the tag's run would fail the same way.

## 3. Pick the version

```
git tag --list 'v*' --sort=-v:refname
```

- A version is `v<major>.<minor>.<patch>`, and a release candidate adds `-rc.<n>`: `v1.0.0-rc.1`, `v1.0.0-rc.2`, then `v1.0.0`. The dot before the number is part of it; the export fails on any other shape.
- The human says which kind of release this is. When they haven't, propose the next release candidate of the version in progress and ask.
- After `v1.0.0`: a fix is a patch (`v1.0.1`), new content is a minor (`v1.1.0`).
- A tag is never moved or reused. A release that went wrong is followed by the next number.

## 4. Check what the build will send

```
grep -n custom_features export_presets.cfg
```

The first line is the Web preset. With `talo_dev` there, the release sends dev data; without it, live data, which can't be undone for the players it reaches (`docs/online.md`, When it's on). Tell the human which one this release is. Changing it is a PR of its own, not part of a release.

## 5. Tag it

Show the human the version, the commit, dev or live data, and the PR titles since the last release (`git log --format=%s <last tag>..<sha>`). Once they agree:

```
gh release create <version> --target <full sha> --generate-notes --prerelease
```

Leave `--prerelease` out for a full release. The notes are the changelog: GitHub lists the PRs merged since the last release. When the human wants a few lines for players on top, add them with `--notes`, which goes above the generated list.

## 6. Watch it go out

```
gh run list --workflow deploy-web.yml --branch <version> --limit 1 --json databaseId,headBranch,url
gh run watch <id> --exit-status
```

`headBranch` must be the version: a run for anything else is not this release.

When it passes, tell the human the version is on itch.io and that the build label on the main menu should read it. When it fails, the last build is still on itch.io: report the failing step, and after the fix is merged release the next number.
