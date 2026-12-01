class_name Campaign
## The levels, played in order, and how far through them the player has got. A level is a
## stage of the one run, in its own star system: Level 1 in Vela, Level 2 in Lyra, Level 3 in
## Sol. It is done once a promotion there opens the next system, and the next level is
## open once the one before is done. The run as each level began is kept, so a level can be
## restarted or played again with what was earned before it; starting one over replaces the
## run, and how far the player has got stays.
## It keeps nothing itself: the run and the campaign's record are in [code]SaveGame[/code],
## and the game scene adds to the record at every save ([method record]). The record also
## keeps the ending the player chose last ([method finish]), which the end screen
## and the main menu's background show.

## The ending: The Boss kicked into the black hole, or saved. NONE before the last choice.
enum Ending { NONE = 0, KILLED = 1, SAVED = 2 }

const LEVELS: Array[Level] = [
	preload("res://shared/level_art/level_1.tres"),
	preload("res://shared/level_art/level_2.tres"),
	preload("res://shared/level_art/level_3.tres"),
]
const GAME_SCENE := "res://game/solar_system/solar_system.tscn"
## The key of a started run that holds only the level it fast-forwards to
## ([method fast_forward]); never saved.
const FAST_FORWARD_KEY := "fast_forward"
## The key of a run the last choice has ended ([method finish]), or a firing in a level
## with no kept start ([method forfeit]): nothing is in progress.
const FINISHED_KEY := "finished"
## The record's key for the levels whose loading screen has shown its first tip, by number.
const FIRST_TIPS_KEY := "first_tips"
## How the record writes each ending.
const ENDING_KEYS: Dictionary[Ending, String] = {Ending.KILLED: "killed", Ending.SAVED: "saved"}


## [param level]'s number, from 1.
static func number(level: Level) -> int:
	return LEVELS.find(level) + 1


## The level the saved run is in, or null without a save. A save from before saves kept
## their star system counts as Level 1.
static func get_in_progress() -> Level:
	if not _has_run():
		return null
	var system := SavedStarMap.get_system(SavedStarMap.of(SaveGame.get_saved_run()))
	return LEVELS[0] if system.is_empty() else find(system)


## Whether the player has been promoted out of [param level], in this run or an earlier one.
static func is_done(level: Level) -> bool:
	return count_done() >= number(level)


## Whether [param level]'s loading screen has yet to show its first tip: it never has, and
## the player has never finished the level. Failing or restarting the level changes neither,
## so the tip shows once.
static func owes_first_tip(level: Level) -> bool:
	var shown: Dictionary = SaveGame.read_campaign().get(FIRST_TIPS_KEY, {})
	return not is_done(level) and not shown.has(str(number(level)))


## [param level]'s loading screen has shown its first tip, so it isn't owed again.
static func mark_first_tip_shown(level: Level) -> void:
	var campaign := SaveGame.read_campaign()
	var shown: Dictionary = campaign.get(FIRST_TIPS_KEY, {})
	shown[str(number(level))] = true
	campaign[FIRST_TIPS_KEY] = shown
	SaveGame.write_campaign(campaign)


## Whether [param level] can be played: the first, or one whose level before it is done.
static func is_open(level: Level) -> bool:
	return number(level) == 1 or count_done() >= number(level) - 1


## How many levels the player has finished, in this run or an earlier one.
static func count_done() -> int:
	var done := int(SaveGame.read_campaign().get("done", 0))
	# A save from before the campaign's record knows only how far its run got.
	var star_map := SavedStarMap.of(SaveGame.get_saved_run())
	return maxi(done, SavedStarMap.count_done(star_map, LEVELS.size()))


## Whether anything is kept that [method reset] would delete.
static func has_progress() -> bool:
	return SaveGame.has_save() or not SaveGame.read_campaign().is_empty()


## Whether playing [param level] would replace the run in progress, rather than continue
## it: Level 1 or a level with a kept start, while the run is in another level.
static func replaces_run(level: Level) -> bool:
	var in_progress := get_in_progress()
	if in_progress == null or in_progress == level:
		return false
	return number(level) == 1 or not _kept_start(level).is_empty()


## Forgets the run and how far the player has got, so only Level 1 is open.
static func reset() -> void:
	SaveGame.delete()


## Plays [param level]: the run where it stands when it is in progress, else from where the
## level began. Level 1 begins a new run, on the tutorial if [param tutorial]. A level the
## run hasn't begun yet continues the run, which leads there.
static func play(level: Level, tutorial := false) -> void:
	if level == get_in_progress():
		Events.level_started.emit(number(level), "continue")
		SaveGame.continue_saved()
	else:
		Events.level_started.emit(number(level), "play_again" if is_done(level) else "new")
		_start(level, tutorial)
	SceneFlow.go_to(GAME_SCENE, level)


## Starts [param level] over from where it began, as [method play] starts one not in progress.
static func restart(level: Level, tutorial := false) -> void:
	Events.level_started.emit(number(level), "restart")
	_start(level, tutorial)
	SceneFlow.go_to(GAME_SCENE, level)


## The player was fired in [param level]: the run goes back to where the level began, as
## restarting it would put it, without starting it, so Continue never brings back the run
## they were fired from. In Level 1, or with no kept start, nothing is left in progress.
static func forfeit(level: Level) -> void:
	var start := _kept_start(level)
	SaveGame.write({FINISHED_KEY: true} if number(level) == 1 or start.is_empty() else start)


## The debug panel's Fast-forward: forgets everything, as [method reset] does, and starts a
## run that the game scene takes to [param level] as a player would come to it ([FastForward]):
## promoted out of the level before it with what such a player has, and then the jump.
static func fast_forward(level: Level) -> void:
	_fast_forward(number(level))


## The debug panel's Fast-forward to the ending: as [method fast_forward], to just past the
## last level, where its goals are met and the bus docks to meet The Boss ([BossPickUp]).
static func fast_forward_to_ending() -> void:
	_fast_forward(LEVELS.size() + 1)


## The level number [param run], as the game scene claimed it, fast-forwards to, one past the
## last for the ending, or 0 when it is a run to play as it is ([method fast_forward]).
static func get_fast_forward(run: Dictionary) -> int:
	return int(run.get(FAST_FORWARD_KEY, 0))


## Adds a save of the [param run] to the record: [param done] levels finished, and, when
## [param entered] says the run has just come into [param system], the run as its level
## began.
static func record(run: Dictionary, system: String, done: int, entered: bool) -> void:
	var campaign := SaveGame.read_campaign()
	campaign["done"] = maxi(int(campaign.get("done", 0)), done)
	var level := find(system)
	var starts: Dictionary = campaign.get("starts", {})
	if entered and level and number(level) > 1:
		starts[str(number(level))] = run
	campaign["starts"] = starts
	SaveGame.write_campaign(campaign)


## The player has made the last choice: keeps [param ending] as the one they chose, over
## any chosen before, counts every level done, and ends the run, so nothing is left in
## progress. Each level's card plays it again from where it began.
static func finish(ending: Ending) -> void:
	var campaign := SaveGame.read_campaign()
	campaign["ending"] = ENDING_KEYS[ending]
	campaign["done"] = LEVELS.size()
	SaveGame.write_campaign(campaign)
	# The game saves only with the bus docked at a planet, and from the last choice on it
	# waits at the spot by the black hole or has jumped away, so nothing saves over this
	# before the end screen.
	SaveGame.write({FINISHED_KEY: true})


## The ending the player chose last, NONE until they have made the last choice.
static func get_ending() -> Ending:
	var key := str(SaveGame.read_campaign().get("ending", ""))
	for ending: Ending in ENDING_KEYS:
		if ENDING_KEYS[ending] == key:
			return ending
	return Ending.NONE


static func _fast_forward(to: int) -> void:
	reset()
	SaveGame.start_run({FAST_FORWARD_KEY: to})
	SceneFlow.go_to(GAME_SCENE)


# A kept start takes over the save at once, as a new run does, so quitting straight after
# never brings back the run it replaced.
static func _start(level: Level, tutorial: bool) -> void:
	var start := _kept_start(level)
	if number(level) == 1:
		SaveGame.start_new_with_tutorial(tutorial)
	elif not start.is_empty():
		SaveGame.write(start)
		SaveGame.start_run(start)
	elif _has_run():
		SaveGame.continue_saved()
	else:
		SaveGame.start_new()


# Whether there is a run to continue: saved, and not ended by the last choice.
static func _has_run() -> bool:
	return SaveGame.has_save() and not SaveGame.get_saved_run().get(FINISHED_KEY, false)


# The run as it entered [param level], or empty when none is kept.
static func _kept_start(level: Level) -> Dictionary:
	var starts: Dictionary = SaveGame.read_campaign().get("starts", {})
	return starts.get(str(number(level)), {})


## The level played in [param system], by its node name, or null.
static func find(system: String) -> Level:
	for level: Level in LEVELS:
		if level.star_system == system:
			return level
	return null
