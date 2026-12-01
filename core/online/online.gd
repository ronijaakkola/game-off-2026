extends Node
## The online services, through Talo (https://trytalo.com): the player's identity, analytics
## events and stats, leaderboards and play sessions. Game code calls this, not Talo.
##
## Online can go on only in release web builds with an access key in
## core/online/talo_settings.cfg. Editor runs, desktop builds, headless runs (CI, check.py,
## tests) and debug web builds send nothing, the last unless asked to ([constant DEBUG_QUERY]).
## Where it can, it goes on only once the player has agreed to share their gameplay data
## ([member Settings.share_gameplay_data]), and goes off the moment they stop sharing. Every
## call is safe when offline: it does nothing, or returns an empty result. docs/online.md has
## the setup.

## Keeps the player's anonymous identifier between sessions.
const PLAYER_PATH := "user://online.cfg"
## The Talo alias service for players who haven't signed in to anything.
const SERVICE := "anonymous"
## The player prop holding the name the player picked. The dashboard's display name prop key
## must be this, so leaderboards show it.
const NAME_PROP := "name"
## How often queued stat changes are sent, and any event a failed send left behind.
const FLUSH_SECONDS := 15.0
## How long after an event is tracked the queue is sent, so events tracked together go out
## in one request. Closing a browser tab loses only what was tracked in this long before it.
const SEND_SECONDS := 0.5
## Events tracked before the player is identified wait for it, up to this many.
const MAX_WAITING_EVENTS := 50
## How long to wait before identifying again after it fails. Each failure doubles the wait, up to
## IDENTIFY_RETRY_MAX_SECONDS.
const IDENTIFY_RETRY_SECONDS := 5.0
const IDENTIFY_RETRY_MAX_SECONDS := 60.0
const TRACKING := preload("res://core/online/tracking.gd")
## In the page's address, turns Online on for this visit to a debug build: a pull request's
## preview build opened as [code].../pr-preview/pr-123/?online[/code].
const DEBUG_QUERY := "online"
## With Ctrl held, turns developer mode on or off.
const DEVELOPER_KEY := KEY_F2
## What the notice says for a few seconds after the key, by the mode it turned to.
const DEVELOPER_NOTICES: Dictionary[bool, String] = {
	true: "Developer mode on: this browser sends nothing online",
	false: "Developer mode off: reload the page to go online",
}
const NOTICE_SECONDS := 4.0

var _waiting_events: Array[Dictionary] = []
# Whether the player has answered the data consent dialog, kept in PLAYER_PATH.
var _consent_answered := false
# Whether Online talks to Talo now: set up, identifying or identified.
var _started := false
var _flush_timer: Timer
var _stat_changes: Dictionary[String, float] = {}
var _identify_retry_seconds := IDENTIFY_RETRY_SECONDS
var _identify_retry: Timer
var _developer_mode := false
var _debug_online := false
var _send_soon: Timer
# Stat changes sent by themselves ([method add_stat_now]) that Talo hasn't answered yet.
var _stats_on_their_way := 0
# Keeps the browser's callback alive: JavaScript holds no reference of its own.
var _page_hidden: JavaScriptObject
# The live config's props, once it has arrived.
var _config: Dictionary[String, String] = {}


func _ready() -> void:
	# Flush while the game is paused too.
	process_mode = PROCESS_MODE_ALWAYS
	add_child(TRACKING.new())
	var file := ConfigFile.new()
	file.load(PLAYER_PATH)  # A missing file is no developer's.
	_developer_mode = file.get_value("player", "developer", false)
	_consent_answered = file.get_value("player", "consent_answered", false)
	if OS.has_feature("web"):
		var asked := "new URLSearchParams(location.search).has('%s')" % DEBUG_QUERY
		_debug_online = bool(JavaScriptBridge.eval(asked))
	apply_sharing()
	# The live config asks nothing of the player and sends nothing about them, so it is read
	# wherever Online can go on, whether or not the player shares their gameplay data.
	if can_go_online():
		_load_config()


## Starts Online when it is enabled and stops it when it isn't. Settings calls it as the
## player turns sharing their gameplay data on or off.
func apply_sharing() -> void:
	if is_enabled():
		_start()
	elif _started:
		_stop()


func _start() -> void:
	if _started:
		return
	_started = true
	if not _flush_timer:
		_set_up()
	_flush_timer.start(FLUSH_SECONDS)
	# Sessions come from the socket. Turned on here rather than in the settings file, so the
	# socket also reconnects after a dropped connection. A reset, as it may have been opened
	# and closed before in this visit.
	Talo.settings.auto_connect_socket = true
	Talo.socket.reset_connection()
	_identify()


# Nothing more goes out: what waits to be sent is dropped, the session ends and Talo forgets
# the requests it would have tried again.
func _stop() -> void:
	_started = false
	for timer: Timer in [_flush_timer, _send_soon, _identify_retry]:
		timer.stop()
	_identify_retry_seconds = IDENTIFY_RETRY_SECONDS
	_waiting_events.clear()
	_stat_changes.clear()
	Talo.events.clear_queue()
	Talo.continuity_manager.clear_requests()
	Talo.settings.auto_connect_socket = false
	Talo.socket.close_connection()


func _set_up() -> void:
	_flush_timer = Timer.new()
	_flush_timer.timeout.connect(flush)
	add_child(_flush_timer)
	_send_soon = Timer.new()
	_send_soon.one_shot = true
	_send_soon.timeout.connect(flush)
	add_child(_send_soon)
	_flush_as_page_hides()
	_identify_retry = Timer.new()
	_identify_retry.one_shot = true
	_identify_retry.timeout.connect(_identify)
	add_child(_identify_retry)
	Talo.players.identified.connect(_on_identified)
	# Talo tries once. Without this, a failed identify (no network at boot and no cached player, or
	# Talo failing the request) leaves Online unidentified for the rest of the visit.
	Talo.players.identification_failed.connect(_on_identification_failed)


# In every build, the release build above all: it is how the team plays the released game.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or not key.ctrl_pressed:
		return
	if key.physical_keycode == DEVELOPER_KEY:
		set_developer_mode(not is_developer_mode())
		_show_notice(DEVELOPER_NOTICES[is_developer_mode()])
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Talo sends its event queue then too, but not the stat changes queued here.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		flush()


## True when Online talks to Talo: where it can ([method can_go_online]), once the player
## shares their gameplay data.
func is_enabled() -> bool:
	return can_go_online() and Settings.share_gameplay_data


## True where Online could talk to Talo if the player shares their gameplay data: a web build
## with an access key, out of developer mode. A debug build, such as a pull request's preview
## build, only when its page's address asks for it ([constant DEBUG_QUERY]), so the team's
## everyday builds send nothing.
func can_go_online() -> bool:
	if _developer_mode or (OS.is_debug_build() and not _debug_online):
		return false
	return OS.has_feature("web") and not Talo.settings.access_key.is_empty()


## True where Online could go on and the player hasn't yet said whether to share their
## gameplay data: the main menu asks with the data consent dialog.
func needs_consent() -> bool:
	return can_go_online() and not _consent_answered


## Keeps the player's answer to the data consent dialog: share their gameplay data or not.
## It isn't asked again in this browser; Settings changes it from then on.
func answer_consent(share: bool) -> void:
	_consent_answered = true
	var file := ConfigFile.new()
	file.load(PLAYER_PATH)
	file.set_value("player", "consent_answered", true)
	file.save(PLAYER_PATH)
	Settings.share_gameplay_data = share


## Whether what this build sends is dev data, which Talo keeps apart from the players': a
## debug build, or any build exported with Talo's [code]talo_dev[/code] feature, as the Web
## preset has until the game is released (docs/online.md).
func is_dev_data() -> bool:
	return Talo.settings.is_debug_build()


## Whether this browser is a developer's, which sends nothing online, so the team can play
## the released game without adding to its data. Kept in [constant PLAYER_PATH].
func is_developer_mode() -> bool:
	return _developer_mode


## Turns developer mode on or off, for this visit and every later one. On, nothing more is
## sent at once. Off, Online starts with the next visit: it sets itself up as the game boots.
func set_developer_mode(on: bool) -> void:
	_developer_mode = on
	var file := ConfigFile.new()
	file.load(PLAYER_PATH)
	file.set_value("player", "developer", on)
	file.save(PLAYER_PATH)


## True once Talo knows who the player is. Calls before then wait (events) or do nothing.
func is_identified() -> bool:
	return is_enabled() and Talo.has_identity()


## Tracks the analytics event [param event_name], sent [constant SEND_SECONDS] later with any
## tracked meanwhile. Each value in [param props] becomes a string. Talo adds the OS, game
## version and window size to every event.
func track(event_name: String, props: Dictionary[String, Variant] = {}) -> void:
	if not is_enabled():
		return
	var text_props: Dictionary[String, String] = {}
	for key: String in props:
		text_props[key] = str(props[key])
	if is_identified():
		Talo.events.track(event_name, text_props)
		if _send_soon.is_stopped():
			_send_soon.start(SEND_SECONDS)
	elif _waiting_events.size() < MAX_WAITING_EVENTS:
		_waiting_events.append({name = event_name, props = text_props})


## Adds [param change] to the player's stat [param internal_name], sent with the next batch. The
## stat must exist in the Talo dashboard, or the batch logs an error.
func add_stat(internal_name: String, change := 1.0) -> void:
	if is_enabled():
		_stat_changes[internal_name] = _stat_changes.get(internal_name, 0.0) + change


## Adds [param change] to the player's stat [param internal_name] at once, in a request of
## its own, for a total shown straight after ([method get_stat_total]). Before the player is
## identified it goes with the first batch after, as [method add_stat] does. Talo refuses a
## change past the stat's limits, such as a second vote in a stat that takes one a player.
func add_stat_now(internal_name: String, change := 1.0) -> void:
	if not is_identified():
		add_stat(internal_name, change)
		return
	_stats_on_their_way += 1
	await Talo.stats.track(internal_name, change)
	_stats_on_their_way -= 1


## The stat [param internal_name]'s total over all players, once every [method add_stat_now]
## still on its way has been answered, so it counts them. -1 when offline or the request
## fails, which Talo gives up on after 15 seconds.
func get_stat_total(internal_name: String) -> float:
	if not is_identified():
		return -1.0
	while _stats_on_their_way > 0:
		await get_tree().process_frame
	var stat := await Talo.stats.find(internal_name)
	return stat.global_value if stat else -1.0


## Sends queued events and stat changes now. A timer, the window losing focus and the page
## being hidden also send them.
func flush() -> void:
	if not is_identified():
		return
	for internal_name: String in _stat_changes:
		Talo.stats.track(internal_name, _stat_changes[internal_name])
	_stat_changes.clear()
	Talo.events.flush()


## Submits [param score] to the leaderboard [param leaderboard] (its internal name in the
## dashboard), with [param props] stored on the entry. Returns the entry, whose
## [code]position[/code] is the player's rank from 0, or null when offline or the request fails.
func submit_score(
	leaderboard: String, score: float, props: Dictionary[String, Variant] = {}
) -> TaloLeaderboardEntry:
	if not is_identified():
		return null
	var result := await Talo.leaderboards.add_entry(leaderboard, score, props)
	return result.entry if result.success else null


## The best [param limit] entries of [param leaderboard], best first, up to one page (50). Each
## entry's [code]player_alias.display_name[/code] is the player's name. Empty when offline or the
## request fails.
func get_scores(leaderboard: String, limit := 10) -> Array[TaloLeaderboardEntry]:
	if not is_enabled():
		return []
	var page := await Talo.leaderboards.get_entries(leaderboard)
	if page == null:
		return []
	return page.entries.slice(0, limit)


## True when [param entry] is one of this player's own.
func is_own(entry: TaloLeaderboardEntry) -> bool:
	return is_identified() and entry.player_alias.player.id == Talo.current_player.id


## The name the player picked for leaderboards, or "" before they pick one or while offline.
func get_player_name() -> String:
	return Talo.current_player.get_prop(NAME_PROP) if is_identified() else ""


## Sets the name leaderboards show for this player, on every entry they've submitted. Does
## nothing until the player is identified.
func set_player_name(player_name: String) -> void:
	if is_identified():
		Talo.current_player.set_prop(NAME_PROP, player_name)


## What the live config, the keys and values set in the Talo dashboard, has for [param key].
## "" while offline, before it has arrived ([signal Events.online_config_loaded]) and for a
## key it doesn't have.
func get_config(key: String) -> String:
	return _config.get(key, "")


# Says [param text] at the top of the screen, over everything, for a few seconds.
func _show_notice(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	var label := Label.new()
	label.text = text
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	layer.add_child(label)
	add_child(layer)
	get_tree().create_timer(NOTICE_SECONDS, true, false, true).timeout.connect(layer.queue_free)


func _on_identified(_alias: TaloPlayerAlias) -> void:
	if not _started:
		return
	for event: Dictionary in _waiting_events:
		Talo.events.track(event.name, event.props)
	_waiting_events.clear()
	flush()


# A browser hides the page as its tab is switched away from or closed. It says so itself
# here, so sending then doesn't lean on Godot's focus notification coming on the web. A
# closing tab may still drop the request, which is why events don't wait in the queue
# (SEND_SECONDS).
func _flush_as_page_hides() -> void:
	var document := JavaScriptBridge.get_interface("document")
	if not document:
		return
	_page_hidden = JavaScriptBridge.create_callback(func(_args: Array) -> void: flush())
	document.addEventListener("visibilitychange", _page_hidden)


# Asked once a visit, as the game boots, with no player needed. Talo answers from its copy
# of the last one while the network is down, and with nothing when it has none.
func _load_config() -> void:
	var config := await Talo.game_config.get_live_config()
	if config == null:
		return
	for prop: TaloProp in config.props:
		if prop.value != null:
			_config[prop.key] = str(prop.value)
	Events.online_config_loaded.emit()


func _on_identification_failed(_error: TaloIdentifyError) -> void:
	if not _started:
		return
	_identify_retry.start(_identify_retry_seconds)
	_identify_retry_seconds = minf(_identify_retry_seconds * 2.0, IDENTIFY_RETRY_MAX_SECONDS)


func _identify() -> void:
	Talo.players.identify(SERVICE, _identifier())


# Made on first run and kept in PLAYER_PATH, so the player stays the same player while the
# browser keeps user://.
func _identifier() -> String:
	var file := ConfigFile.new()
	file.load(PLAYER_PATH)  # A missing file means a new player.
	var identifier: String = file.get_value("player", "identifier", "")
	if identifier.is_empty():
		identifier = Crypto.new().generate_random_bytes(16).hex_encode()
		file.set_value("player", "identifier", identifier)
		file.save(PLAYER_PATH)
	return identifier
