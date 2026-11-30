class_name PlayLog
extends Node
## The level's play clock and what the player did in it, told to the signal bus for the
## analytics (core/online/tracking.gd): the tutorial starting and ending, a checkpoint every
## [constant CHECKPOINT_SECONDS] of play, each upgrade the player researches, the level
## done, and the bus jumping into the next one. A level starting from a menu is the
## [Campaign]'s to tell.
## The clock counts seconds as the player lives them, whatever the game's pace, and stops
## while the game is paused or a loading screen shows. It and the counts start over as the
## bus first comes into the next level's star system, and are saved with the run
## ([GameSaver]), so a level played over several visits is timed over all of them. Going
## between stars through the stargate changes no level.
## It tells nothing of what happens before the scene's first frame: a continued run's
## upgrades going back on the bus, or the debug panel's fast-forward.

## Seconds of play between checkpoints.
const CHECKPOINT_SECONDS := 60.0

@export var star_map: StarMap
@export var cabin: Cabin
@export var bus: FrameshiftBus
## Whose upgrades are counted, and whose ledger holds the ratings.
@export var research_lab: ResearchLab
@export var tutorial: Tutorial

# Whether the scene's first frame has come.
var _watching := false
# The level the bus plays, from 1.
var _level := 0
# How many levels are done.
var _done := 0
# The last level told as done, so each is told once: the last level's promotion and the
# last choice would both tell it.
var _told_done := 0
var _seconds := 0.0
var _deliveries := 0
var _kicks := 0
var _tows := 0
# Requests served in the level by who served them ([enum RequestServing.Server]), those
# left open as their passenger left, and the seconds the served ones were open in all.
var _requests: Dictionary[RequestServing.Server, int] = {}
var _requests_left_open := 0
var _request_seconds := 0.0
var _tutorial_told := false


func _ready() -> void:
	cabin.delivered.connect(func(_passenger: Passenger, _payout: int) -> void: _deliveries += 1)
	cabin.kicked.connect(_on_kicked)
	cabin.request_served.connect(_on_request_served)
	cabin.request_left_open.connect(func(_passenger: Passenger) -> void: _requests_left_open += 1)
	bus.towed.connect(func(_planet: Planet) -> void: _tows += 1)
	research_lab.bought.connect(_on_bought)
	star_map.changed.connect(_on_star_map_changed)
	tutorial.finished.connect(_on_tutorial_finished)
	Events.ending_chosen.connect(_complete.unbind(1))


func _process(delta: float) -> void:
	# A loading screen waits for the player's Start over the running scene.
	if SceneFlow.is_busy():
		return
	if not _watching:
		_watching = true
		_level = _find_level()
		_done = star_map.count_done()
	if tutorial.is_running() and not _tutorial_told:
		_tutorial_told = true
		Events.tutorial_started.emit()
	var minute := get_minute()
	_seconds += delta / maxf(Engine.time_scale, 0.01)
	if get_minute() > minute:
		Events.level_checkpoint_reached.emit(_level, get_minute(), get_stats())


## Seconds of play in the level so far.
func get_seconds() -> float:
	return _seconds


## Whole minutes of play in the level so far.
func get_minute() -> int:
	return int(_seconds / CHECKPOINT_SECONDS)


## How the run stands, as the analytics take it: deliveries, kicks by the player and tows
## in this level, the requests served there by the player, the bus's amenities and the
## stations, those left open as their passenger left and how long the served ones waited on
## average, the ratings, the upgrades owned, and whether the player has stayed in the level
## after its promotion.
func get_stats() -> Dictionary[String, Variant]:
	var ledger := research_lab.ledger
	return {
		"deliveries": _deliveries,
		"kicks": _kicks,
		"tows": _tows,
		"requests_player": _requests.get(RequestServing.Server.PLAYER, 0),
		"requests_amenity": _requests.get(RequestServing.Server.AMENITY, 0),
		"requests_station": _requests.get(RequestServing.Server.STATION, 0),
		"requests_left_open": _requests_left_open,
		"request_wait": snappedf(_request_seconds / maxi(_count_requests(), 1), 0.1),
		"recent_rating": snappedf(ledger.get_recent_rating(), 0.01) if ledger else 0.0,
		"average_rating": snappedf(ledger.get_average_rating(), 0.01) if ledger else 0.0,
		"upgrades": _count_upgrades(),
		"promoted": star_map.count_done() >= _level,
	}


## The clock and the counts, for a save game.
func to_save() -> Dictionary:
	return {
		"seconds": _seconds,
		"deliveries": _deliveries,
		"kicks": _kicks,
		"tows": _tows,
		"requests": _requests.duplicate(),
		"requests_left_open": _requests_left_open,
		"request_seconds": _request_seconds,
	}


## Puts back what [method to_save] gave.
func load_save(saved: Dictionary) -> void:
	_seconds = float(saved.get("seconds", 0.0))
	_deliveries = int(saved.get("deliveries", 0))
	_kicks = int(saved.get("kicks", 0))
	_tows = int(saved.get("tows", 0))
	_requests.clear()
	# JSON gives the servers back as text.
	var requests: Dictionary = saved.get("requests", {})
	for server: Variant in requests:
		_requests[int(server) as RequestServing.Server] = int(requests[server])
	_requests_left_open = int(saved.get("requests_left_open", 0))
	_request_seconds = float(saved.get("request_seconds", 0.0))


# A promotion makes a level done, and the bus coming into the next level's system starts it.
func _on_star_map_changed() -> void:
	if not _watching:
		return
	if star_map.count_done() > _done:
		_complete()
	var level := _find_level()
	if level == _level:
		return
	_level = level
	_seconds = 0.0
	_deliveries = 0
	_kicks = 0
	_tows = 0
	_requests.clear()
	_requests_left_open = 0
	_request_seconds = 0.0
	Events.level_started.emit(_level, "jump")


func _complete() -> void:
	_done = star_map.count_done()
	if _level <= _told_done:
		return
	_told_done = _level
	Events.level_completed.emit(_level, _seconds, get_stats())


# Only the player's own kicks count: a VIP or The Boss making room is the game's.
func _on_kicked(_passenger: Passenger, made_room: bool) -> void:
	if not made_room:
		_kicks += 1


func _on_request_served(
	_passenger: Passenger, server: RequestServing.Server, waited: float
) -> void:
	_requests[server] = _requests.get(server, 0) + 1
	_request_seconds += waited


func _count_requests() -> int:
	var count := 0
	for served: int in _requests.values():
		count += served
	return count


func _on_bought(upgrade: Upgrade) -> void:
	Events.upgrade_researched.emit(upgrade.title, _level, get_minute(), _count_upgrades())


func _on_tutorial_finished() -> void:
	Events.tutorial_finished.emit(tutorial.was_skipped())


func _count_upgrades() -> int:
	var count := 0
	for tree: ResearchTree in research_lab.trees:
		for upgrade: Upgrade in tree.upgrades:
			if research_lab.get_research().is_researched(upgrade):
				count += 1
	return count


# The level played in the furthest system the bus has reached, 0 for none.
func _find_level() -> int:
	return Campaign.number(Campaign.find(String(star_map.get_furthest().name)))
