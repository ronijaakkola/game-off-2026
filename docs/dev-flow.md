# Dev flow

Where each check runs on the way from a change to itch.io, for an agent and for a human. The commands themselves are in README.md, Checks.

Mint boxes are gates: nothing moves on until they pass. Dashed boxes apply only to some changes.

## 1. Agent

![Agent flow: session start, the lint hook after every edit, checks as the change needs them, check.py all before handoff](figures/dev-flow-agent.svg)

The lint hook is the only check the agent can't skip. The rest it runs because CLAUDE.md tells it to, so the handoff must paste the `check.py all` result lines as printed.

## 2. Human

![Human flow: one-time setup, the editor's checks while working, check.py all before pushing](figures/dev-flow-human.svg)

Run `uv run tools/check.py all` before pushing. It is the same run as the PR's required checks, so a pass here means CI passes unless main moved. Before merge, only the optional preview build exports the game, so a change to export presets, `project.godot` or `addons/` also needs `uv run tools/check.py export`. Otherwise the break first shows up when the export on main fails.

## 3. Commit to itch.io

![Shared pipeline: commit hooks, the two required PR checks, squash and merge, and the run on main that checks and exports the merged commit, and the run on the release branch that sends a build on to itch.io](figures/dev-flow-pipeline.svg)

## 4. Releasing

The itch.io build is whatever is on the `release` branch. Pushing there starts `deploy-web`, which runs `check.py all` and the export on that commit and pushes it to itch.io; a push to `main` is checked and exported but goes nowhere, and a tag deploys nothing. The `release` skill (`/release`) walks an agent through it; by hand, with a fix already merged to `main`:

```
git switch -c fix-release/<name> origin/release
git cherry-pick -x <the fix's squash commit on main>
```

Open a PR from that branch into `release`, with the usual checks, and squash and merge it.

- **A fix goes in twice:** through a PR into `main` first, then as a cherry-pick (`-x` records the commit it came from) in a PR into `release`. Merging or fast-forwarding `main` into `release` would send everything else on `main` with it, so `release` takes only the commits picked for it.
- **The version comes from the branch:** the newest plain version tag on `release` (`v1.0.0`; a `-rc` tag doesn't count), with the patch raised by one for each commit since it, counting first parents. The first build is `v1.0.0`, then `v1.0.1`, `v1.0.2`. The export puts it on the build label and in every Talo event. Nothing in the repo is bumped; a new minor or major starts from a new tag of its own on `release`. A tag is never moved or reused.
- **A failed check keeps the last build:** the push to itch.io is the last step, after `check.py all` and the export.
- **One deploy at a time:** a later push to `release` waits for the one running, which is never cancelled.
- **Who may push to `release`, and whether it needs a PR,** is set on GitHub, not in the repo.
- **Dev or live data is not the release's business:** a build sends dev data for as long as the Web preset has `talo_dev` (`docs/online.md`, When it's on).

## Editing the figures

Open a `.excalidraw` file at [excalidraw.com](https://excalidraw.com), edit it, save it back over the file, then export it as SVG over the `.svg` beside it with Background on, Dark mode off and Embed scene off. Use only the three colors already in the figure: the background `#1d1d23`, white `#f4f4f5` and mint `#a8e6cf`. Text on a mint box uses the background color.
