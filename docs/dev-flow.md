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

![Shared pipeline: commit hooks, the two required PR checks, squash and merge, and the run on main that checks and exports the merged commit, which a version tag sends on to itch.io](figures/dev-flow-pipeline.svg)

## 4. Releasing

The itch.io build changes only when a commit of `main` gets a version tag. The `release` skill (`/release`) walks an agent through it; by hand:

```
gh release create v1.0.0-rc.1 --target <commit on main> --generate-notes --prerelease
```

- **The tag is the version:** `v1.0.0`, or `v1.0.0-rc.1` for a release candidate (no `--prerelease` for a full release). Nothing in the repo is bumped, so a release needs no PR: the export gives the build the tag's version, which the build label shows and every Talo event carries.
- **The tag starts the deploy:** `deploy-web` runs `check.py all` and the export on the tagged commit, then pushes to itch.io. It refuses a tag that isn't on `main` or isn't a version.
- **The notes are the changelog:** `--generate-notes` lists the PRs merged since the last release, by their titles.
- **Dev or live data is not the tag's business:** a build sends dev data for as long as the Web preset has `talo_dev` (`docs/online.md`, When it's on).

## Editing the figures

Open a `.excalidraw` file at [excalidraw.com](https://excalidraw.com), edit it, save it back over the file, then export it as SVG over the `.svg` beside it with Background on, Dark mode off and Embed scene off. Use only the three colors already in the figure: the background `#1d1d23`, white `#f4f4f5` and mint `#a8e6cf`. Text on a mint box uses the background color.
