extends Node
## The signal bus: every bus event, a past-tense fact that parts of the game which
## don't know each other react to. Add an event only when something listens. Declare one
## with its ## comment right above it.
## Analytics listen to all but the last of these (core/online/tracking.gd). A level is its
## number, from 1.

# Bus events are emitted by other scripts, never here.
@warning_ignore_start("unused_signal")

## The player started [param level] from a menu, or the bus jumped into it. [param how] is
## "new", "continue", "restart", "play_again" (a level already done) or "jump".
signal level_started(level: int, how: String)
## [param minute] whole minutes of play have passed in [param level], counting from when
## it began, over every visit. [param stats] is how the run stands ([PlayLog]).
signal level_checkpoint_reached(level: int, minute: int, stats: Dictionary[String, Variant])
## [param level] is done after [param seconds] of play: a promotion opened the next star
## system, or in the last level the player made the last choice. [param stats] is how the
## run stood ([PlayLog]).
signal level_completed(level: int, seconds: float, stats: Dictionary[String, Variant])
## The player researched the upgrade named [param upgrade], [param minute] minutes into
## [param level], and now has [param owned] upgrades.
signal upgrade_researched(upgrade: String, level: int, minute: int, owned: int)
## The tutorial started.
signal tutorial_started
## The tutorial is over: the player went through it, or with [param skipped], skipped it.
signal tutorial_finished(skipped: bool)
## The player made the last choice: with [param killed], The Boss went into the black
## hole, else the bus fled with them.
signal ending_chosen(killed: bool)
## The live config set in the Talo dashboard arrived: [method Online.get_config] answers
## with it from now on.
signal online_config_loaded
