# Online

The game's online services run on [Talo](https://trytalo.com) (plugin 1.3.0, `addons/talo/`): analytics events, stats, play sessions and leaderboards. Game code talks to the `Online` core system (`core/online/online.gd`), which keeps the player's identity, batches what it sends, and stays offline wherever it shouldn't reach the network or the player hasn't agreed to share their gameplay data. Read this before wiring anything to it.

Why Talo: hosted free tier under 10,000 players with every feature, an MIT-licensed Godot plugin, and the dashboard does the analysis. Its limits: a prop value is at most 512 characters and there's no file storage, so uploaded ghost replays don't fit (issue #5 has the comparison with Firestore).

## Setup

Once, by a human:

1. Sign up at [dashboard.trytalo.com](https://dashboard.trytalo.com) and create the game.
2. **API keys** page: create a key with these scopes, read and write unless noted:
   - `players`
   - `events` (write)
   - `gameStats`
   - `leaderboards`
   - `continuityRequests` (write): replays requests that failed while offline.
   - `gameConfig` (read): the live config, which holds the galactic transmission.
3. Paste the key into `access_key` in `core/online/talo_settings.cfg` and commit it. It isn't a secret: the file ships in every build as plain text, so anyone who downloads the game can read it, and committing it spares the team a setup step. Until then, `Online` is offline and a web build logs one error at boot (`Unable to create key file`, from Talo's crypto manager).
4. **Game settings** page: set **Display name prop key** to `name`. Leaderboards then show the name a player picks with `Online.set_player_name()` instead of their random identifier.
5. **Game settings › Data retention**: turn on **Purge dev players**. Every browser that opens a build that sends dev data makes a dev player, and this deletes the ones inactive for 60 days. Leave **Purge live players** off: it deletes real players who stop playing, with their leaderboard entries.
6. **Stats** page: create `ending-killed` and `ending-saved`, the two endings' vote counts (The last choice). For each: **Global** on, default value 0, min value 0, max value 1, max change 1, **Min time between updates** 0. The max value is what keeps it to one vote a player.
7. Check it in a preview build opened with `?online` (Trying it out): click into the game, press Share & start, then open the console (F1) and type `online`. It answers `Online as <identifier>, name not set, session open`, and the player appears on the dashboard's **Players** page.

## When it's on

| Run | Online | Data |
|---|---|---|
| Preview build (web, debug template) | Off | None |
| Preview build opened with `?online` after its address | On | Dev |
| Release build (web, release template) until launch, with the Web preset's `talo_dev` feature | On | Dev |
| itch.io build at launch (web, release template, the feature removed) | On | Live |
| Editor (F5, F6) and desktop builds | Off | None |
| Headless: CI, `check.py`, gdUnit4, agents | Off | None |
| No `access_key` | Off | None |
| Developer mode (below) | Off | None |

Where the table says On, Online still sends nothing until the player agrees (Consent, below).

Only release web builds send anything by themselves, so nobody's local runs or pull request previews reach Talo. A debug web build sends only when its page's address ends in `?online`, for that visit: a pull request's preview at `.../pr-preview/pr-123/?online`, or `check.py export --preview` served locally. Serving a release export locally (`check.py export`) sends as the released build does.

Dev data is marked in the dashboard and kept apart from live data; dev players stay dev. Talo decides it from the build: a debug build is dev, and so is any build exported with the `talo_dev` feature ([Exporting](https://docs.trytalo.com/1.x/godot/exporting)). A build that sends dev data says "Dev data" in the build label on the main menu and the pause menu.

**Until launch, every build sends dev data:** the Web preset in `export_presets.cfg` has `custom_features="talo_dev"`. For the launch build, set it to `""` in a PR of its own, release the merged commit (`docs/dev-flow.md`, Releasing), and check the build label on itch.io no longer says "Dev data". A browser that played a dev build on the same site stays a dev player after launch, so the team's own browsers stay out of the players' data, and their votes on the last choice may not count for the players: cast those from a fresh browser profile.

**Developer mode** turns Online off for one browser, in any build: press Ctrl+F2 anywhere in the game. A notice says which way it went, and the build label on the main menu and the pause menu reads "Developer mode, online off". It is kept in `user://online.cfg`, so it holds for that browser on that site (the itch.io page and a preview build are different sites) until Ctrl+F2 again or the site's data is cleared. Turned on, nothing more is sent at once; turned off, Online starts with the next page load. Each of the team turns it on before playing the released game, so their play stays out of the jam's data. Pressed before answering the data consent dialog, it keeps the dialog away too, and nothing is sent.

Offline, every `Online` call is safe: it does nothing, or returns null or an empty array.

## Consent

Where Online can go on (`Online.can_go_online()`), the main menu asks once, after the title card's click, in the data consent dialog (`ui/main_menu/data_consent.tscn`): two buttons, "Share & start" and "Start without sharing". The answer is `Settings.share_gameplay_data`, off until then, and `Online.answer_consent()` also keeps in `user://online.cfg` that it was asked, so the dialog doesn't come back until the site's data is cleared. From then on the settings screen's Share gameplay data toggle changes it; it shows only where Online can go on.

- Before an answer, and after a no, nothing about the player reaches Talo: no identify, no socket, no events. The one request is the live config's read (The galactic transmission), which carries only the game's access key, so every player sees the team's transmission.
- Turned on, Online starts at once: it identifies and opens the socket.
- Turned off, it stops at once: the socket closes, the session ends, and queued events, stat changes and Talo's requests waiting to be tried again are dropped.
- The end screen asks for no votes after a no, and says "Share gameplay data in Settings to see what others chose".
- `Online.is_enabled()` is `can_go_online()` and the answer together.

## What happens on its own

- **Identity.** Once the player agrees to share, `Online` makes a random identifier, keeps it in `user://online.cfg`, and identifies the player as an `anonymous` alias. If that fails (no network, or Talo is down), it tries again after 5 seconds, doubling the wait up to a minute; events tracked meanwhile wait for it (up to 50), and stat changes go out with the first batch after. Each browser is one player for as long as it keeps `user://`; incognito or blocked storage makes a new player each visit.
- **Sessions.** Talo counts a session while the player is identified on its socket, which `Online` opens. The dashboard shows sessions and average session length. Closing the tab ends the session.
- **Meta props.** Every event carries the OS, the build's version (a release's tag, such as `1.0.0-rc.1`; `application/config/version` from `project.godot` for any other build), the window mode and the window size.

## Wiring things up

Analytics hang off bus events, so gameplay code only emits what happened. `core/online/tracking.gd` is the one place that turns bus events into Talo events and stats: add the bus event to `core/events/events.gd`, emit it, and connect it there.

```gdscript
# core/online/tracking.gd
func _ready() -> void:
	Events.tutorial_finished.connect(_on_tutorial_finished)


func _on_tutorial_finished(skipped: bool) -> void:
	Online.track("tutorial_finished", {"how": "skipped" if skipped else "done"})
```

| Want | Call | Dashboard setup |
|---|---|---|
| Count what players do, broken down by props (which level, how long) | `Online.track(event_name, props)` | None. Name it after its bus event. |
| A running total per player and across all players (deaths, passengers delivered) | `Online.add_stat(internal_name, change)` | Create the stat first: internal name in kebab-case, **Global** on for an all-players total. Leave **Min time between updates** at 0. |
| A high score table | `await Online.submit_score(leaderboard, score, props)` returns the entry; `entry.position` is the rank from 0 | Create the leaderboard: internal name, sort mode, **Unique** on to keep one best entry per player. |
| Show the table | `await Online.get_scores(leaderboard, limit)`; `entry.player_alias.display_name`, `entry.score`, `Online.is_own(entry)` | |
| The player's name on leaderboards | `Online.set_player_name(name)`, `Online.get_player_name()` | The display name prop key (Setup, step 4). |
| A count shown to the player straight after they add to it (the last choice) | `Online.add_stat_now(internal_name)`, then `await Online.get_stat_total(internal_name)`, which waits for the write and is -1 when it can't be read | Create the stat, **Global** on. |
| Send now | `Online.flush()` | |
| A value the team sets without a new build | `Online.get_config(key)`, "" until the live config arrives; `Events.online_config_loaded` says when | Add the key in the dashboard's live config. |

An event goes out half a second after it is tracked, with any tracked meanwhile. Stat changes from `add_stat` queue up and go out every 15 seconds, when the window loses focus (Godot's `NOTIFICATION_APPLICATION_FOCUS_OUT`), when the browser hides the page (`visibilitychange`), and on `Online.flush()`. Event props are strings by the time they reach Talo; the dashboard breaks events down by them, and builds funnels (how many reach level 3 after level 1) and retention from them.

For anything else Talo does (saves, live config, feedback, player props, channels), add a method to `core/online/online.gd` that checks `Online.is_identified()` first, as the others do. Only `core/online/` may name the `Talo` autoload: `check.py lint` fails anywhere else (rule `talo-through-online`), except in tests, `tools/` and `dev_commands.gd`. The [Godot docs](https://docs.trytalo.com/1.x/godot/install) cover each one. Before changing anything live after the jam's deadline, such as live config, check the jam's rules.

## What is tracked

A level is its number, from 1. The game's `PlayLog` (`game/solar_system/play_log.gd`) keeps the level's play clock and counts and emits most of these; `Campaign` emits a level started from a menu.

| Event | When | Props |
|---|---|---|
| `level_started` | A level starts from a menu, or the bus jumps into the next one | `level`, `how`: `new`, `continue`, `restart`, `play_again` (a level already done) or `jump` |
| `level_checkpoint_reached` | Every minute of play in a level | `level`, `minute`, and the run's stats (below) |
| `level_completed` | A promotion opens the next star system; in Level 3, the last choice | `level`, `seconds`, `minutes` (a bucket: `0-5`, `5-10`, `10-15`, `15-20`, `20-30`, `30-45`, `45-60`, `60+`), and the run's stats |
| `upgrade_researched` | The player researches an upgrade | `upgrade` (its title), `level`, `minute`, `owned` (how many they now have) |
| `tutorial_started` | The tutorial starts | |
| `tutorial_finished` | The tutorial ends | `how`: `done` or `skipped` |
| `ending_chosen` | The last choice | `ending`: `killed` or `saved` |

The run's stats: `deliveries`, `kicks` (the player's own) and `tows` in this level, `recent_rating`, `average_rating`, `upgrades` owned, and `promoted`, true while the player stays in a level after its promotion.

Requests are in the run's stats too, counted in this level:

| Prop | Counts |
|---|---|
| `requests_player` | Requests the player served: a held snack, a slid drink |
| `requests_amenity` | Those an amenity on the bus served by itself |
| `requests_station` | Those the station served at a dock, which is where one the player let be ends up |
| `requests_left_open` | Passengers who left the bus with one still open |
| `request_wait` | Seconds a served request was open, on average, at the game's pace |

A request several fed counts for whoever fed it last, the station before the player's hand and that before an amenity.

- **Where players stop** is the last checkpoint a player sent: break `level_checkpoint_reached` down by `level` and `minute`. A player who quits leaves no other trace.
- **Play time** counts unpaused play only, over every visit to the level, and starts over as the bus first comes into the next level.
- **Telling jam data from test data:** every event carries the build's version, which a release gets from its tag.

## The last choice

Each ending has a stat, `ending-killed` and `ending-saved` (Setup, step 6), which `EndingVotes` (`core/online/ending_votes.gd`) adds 1 to at the choice, in a request of its own. The stat's max value of 1 makes its global value the number of players who chose that ending; a player who plays again and chooses the other counts in both. The end screen reads both totals once the write is answered and shows each ending's share, from 3 votes in all (`EndScreen.MIN_VOTES`).

A build that sends dev data votes too, as a dev player, so the count can be tried before launch: in a preview build opened with `?online`, the main menu's debug panel (F2) has Fast-forward to ending. Whether Talo keeps dev players' votes out of the total a live build reads is unconfirmed, so reset both stats in the dashboard as the launch build goes up.

## The galactic transmission

The main menu's update from the team (`ui/main_menu/galactic_transmission.gd`) is three keys in the dashboard's live config, each a plain string:

| Key | Holds | Shown |
|---|---|---|
| `transmission_title` | The title, up to about 28 characters | On one line, cut with an ellipsis |
| `transmission_date` | When it was posted, written as it should read: `30 Nov` | As written; empty shows no date |
| `transmission_message` | A sentence or two, up to about 190 characters | Up to four lines, cut with an ellipsis |

There is one transmission at a time: a new one overwrites the three values. To take it down, delete the title's key or the message's; with either missing or empty the menu shows nothing. No formatting is read. Posting one after the jam's deadline is within the jam's rules.

`Online` asks for the live config once, as the game boots, without waiting for the player to be identified or to agree to share their gameplay data, so a new transmission shows from a player's next visit. Where Online can't go on, nothing shows: the editor, desktop builds, a preview build without `?online`, and a browser in developer mode, so check a new transmission in a browser that isn't in it. Offline, Talo answers with its copy of the last config it read. Unconfirmed until the first build with the scope runs: whether Talo answers before the player is identified, and whether dev and live builds read the same live config. A key without the scope logs one error in the browser's console at each boot, and nothing shows.

To look at it without Talo: `uv run tools/check.py capture res://test/previews/main_menu_preview.tscn -- transmission`, with `long` for the longest one.

## Trying it out

The dev console (F1) has commands for each part. Try them in a pull request's preview build opened with `?online` after its address, in Chrome and Safari. Without it, and in an editor run, they report that Online is offline.

| Command | Does |
|---|---|
| `online` | Shows whether `Online` is on, identified, and has a session |
| `online_track <event>` | Tracks an event and sends it at once |
| `online_score <leaderboard> <score>` | Submits a score and prints its rank |
| `online_scores <leaderboard>` | Prints the top 10 |

To see every request and response in the browser's devtools console, add this to `talo_settings.cfg` and export a preview build, without committing it. Talo logs them in debug builds only.

```ini
[logging]

requests=true
responses=true
```

## Cleaning up

The key ships in the build, so anyone can post any score. For a jam that's accepted; clean up in the dashboard. On a leaderboard's page, an entry can be hidden or its score edited, and the whole board reset. On the **Players** page, a player can be deleted with all their data.

## On the web

- Requests are ordinary HTTPS calls from the page, and Talo's API accepts them from any origin ([its CORS middleware](https://github.com/TaloDev/backend/blob/develop/src/middleware/cors-middleware.ts)). No build with a key has run in a browser yet: the first preview build with one is the test, in Chrome and Safari.
- A closing tab may drop a request the browser hasn't sent yet, so an event tracked in the last half second before it, and up to 15 seconds of `add_stat` changes, can be lost. That is why events don't wait in the queue, and why the checkpoint events exist: what a player sent last is where they stopped.
- Desktop builds quit through Talo, which sends its event queue before quitting. That's why the main menu's Quit sends a close request instead of calling `get_tree().quit()`.
