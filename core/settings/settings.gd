extends Node
## The player's settings: preferences only, never game progress.
## Every change is applied at once, and saved to [constant PATH] once changes stop for
## [constant SAVE_DELAY] seconds, so dragging a slider writes the file once. On the web,
## saves are best effort: without persistent storage, settings last for the session only.
## Every public var is a setting: loaded at start and saved with the rest. Its setter applies
## the value and calls [method _queue_save]. A var that isn't a setting starts with [code]_[/code],
## the only way to keep it out of the file.

const PATH := "user://settings.cfg"
const SECTION := "settings"
const SAVE_DELAY := 0.4
## Where the file keeps whether the data consent dialog was answered, which is no setting.
const CONSENT_SECTION := "data_consent"

## The three volumes start at the middle of their sliders, at the notch, so the player has
## as much room to turn each up as down. The clip levels ([ClipLevels]) and the voices'
## volumes are mixed to sound right there.
var master_volume := 0.5:
	set(value):
		master_volume = value
		Audio.set_volume(Audio.Bus.MASTER, value)
		_queue_save()
var music_volume := 0.5:
	set(value):
		music_volume = value
		Audio.set_volume(Audio.Bus.MUSIC, value)
		_queue_save()
var sfx_volume := 0.5:
	set(value):
		sfx_volume = value
		Audio.set_volume(Audio.Bus.SFX, value)
		_queue_save()
var reduce_motion := false:
	set(value):
		reduce_motion = value
		_queue_save()
## Whether the pointer at a window edge moves the camera. WASD and the arrow keys pan either way.
var edge_scroll := true:
	set(value):
		edge_scroll = value
		_queue_save()
## Whether the player shares their anonymous gameplay data, which turns [code]Online[/code] on
## where it can go on. Off until they agree in the data consent dialog, which asks once
## ([method answer_data_consent]).
var share_gameplay_data := false:
	set(value):
		share_gameplay_data = value
		# Online, an autoload after this one, reads the value itself as it starts.
		if _loaded:
			Online.apply_sharing()
		_queue_save()

var _loaded := false
var _save_timer: Timer
# Whether the player has answered the data consent dialog. Kept in the same file as
# share_gameplay_data, so the answer and whether it was asked are saved together or not at all.
var _consent_answered := false


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	# Settings change in the pause menu, and a hit-stop may slow time.
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer.ignore_time_scale = true
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)

	var file := ConfigFile.new()
	file.load(PATH)  # A missing file leaves the defaults.
	# Assigning every key, defaults included, runs the setters, which apply the values.
	for key: String in get_names():
		set(key, file.get_value(SECTION, key, get(key)))
	_consent_answered = file.get_value(CONSENT_SECTION, "answered", false)
	_loaded = true


## The name of every setting, read from this script's public vars so no list can miss one.
func get_names() -> Array[String]:
	var names: Array[String] = []
	for property: Dictionary in (get_script() as Script).get_script_property_list():
		var property_name: String = property.name
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not property_name.begins_with("_"):
			names.append(property_name)
	return names


## Keeps the player's answer to the data consent dialog, [param share] their gameplay data or
## not. It isn't asked again; [member share_gameplay_data] changes it from then on.
func answer_data_consent(share: bool) -> void:
	_consent_answered = true
	share_gameplay_data = share
	_queue_save()


## Whether the player has answered the data consent dialog ([method answer_data_consent]).
func is_data_consent_answered() -> bool:
	return _consent_answered


## Puts every setting back to its default, and the data consent dialog asks again. Each is
## applied and saved as any change is.
func reset() -> void:
	_consent_answered = false
	# A fresh instance, never in the tree, holds the declared defaults and loads no file.
	var defaults := (get_script() as GDScript).new() as Node
	for key: String in get_names():
		set(key, defaults.get(key))
	defaults.free()


# Quitting from the game, the web build included, writes a change still waiting.
# Closing the browser tab doesn't.
func _exit_tree() -> void:
	if not _save_timer.is_stopped():
		_save_timer.stop()
		_save()


# Each change restarts the wait, so a burst of changes saves once.
func _queue_save() -> void:
	if _loaded:
		_save_timer.start()


func _save() -> void:
	var file := ConfigFile.new()
	for key: String in get_names():
		file.set_value(SECTION, key, get(key))
	file.set_value(CONSENT_SECTION, "answered", _consent_answered)
	file.save(PATH)
