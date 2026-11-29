class_name ButtonSounds
extends Node
## The sounds of the pointer on what can be clicked. Every [BaseButton] that enters the tree
## clicks as it is pressed down, and sounds as the pointer moves onto it while it can be
## pressed. A control that isn't a button calls [method click] and [method hover] itself. A
## button in the [constant QUIET] group makes neither, as one whose press plays a sound to
## be heard on its own. It sounds while the game is paused, for the pause menu. The sounds
## don't stack: a new one starts at once and fades out the one before it, click or hover.

## The group of a button that makes no sound of its own.
const QUIET := &"quiet_press"
const CLICK := preload("res://core/feedback/btn.ogg")
const HOVER := preload("res://core/feedback/hover.ogg")
## How lately the pointer has to have moved, in milliseconds, for what comes under it to
## count as moved onto: what slides under a still pointer is silent.
const MOVED_MSEC := 100
## Seconds of real time a sound takes to fade out as the next one starts.
const FADE_SECONDS := 0.08
## Players taking turns: one for the sound playing and the rest for those still fading.
const PLAYERS := 4

# Their own players, not Audio.play_sfx: a pointer swept down a menu would take its players
# from the game's longer sounds.
var _players: Array[AudioStreamPlayer] = []
# Each player's last fade out, or null.
var _fades: Array[Tween] = []
var _next := 0
# When the mouse last moved, in the clock's milliseconds.
var _moved_at := -MOVED_MSEC


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in PLAYERS:
		var player := AudioStreamPlayer.new()
		player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
		add_child(player)
		_players.append(player)
		_fades.append(null)
	get_tree().node_added.connect(_on_node_added)
	# At launch the first scene is in the tree before an autoload is ready, so node_added
	# has already gone by for its buttons.
	for button: Node in get_tree().root.find_children("*", "BaseButton", true, false):
		_on_node_added(button)


# A touch moves the mouse Godot makes up for it, which is no hover: it only clicks.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_moved_at = Time.get_ticks_msec()


## Plays the click of something pressed.
func click() -> void:
	_play(CLICK)


## Plays the sound of the pointer moving onto something, if it was the pointer that moved.
func hover() -> void:
	if Time.get_ticks_msec() - _moved_at <= MOVED_MSEC:
		_play(HOVER)


func _play(sound: AudioStream) -> void:
	for i: int in PLAYERS:
		_fade_out(i)
	if _fades[_next]:
		_fades[_next].kill()
		_fades[_next] = null
	var player := _players[_next]
	_next = (_next + 1) % PLAYERS
	player.stream = sound
	player.volume_linear = Audio.get_clip_volume(sound)
	player.play()


# A player already fading keeps to its fade, so a quick run of sounds can't draw it out.
func _fade_out(index: int) -> void:
	var player := _players[index]
	if not player.playing or (_fades[index] and _fades[index].is_running()):
		return
	var fade := create_tween().set_ignore_time_scale()
	fade.tween_property(player, ^"volume_linear", 0.0, FADE_SECONDS)
	fade.tween_callback(player.stop)
	_fades[index] = fade


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if not button:
		return
	var down := _on_button_down.bind(button)
	if button.button_down.is_connected(down):
		return
	button.button_down.connect(down)
	button.mouse_entered.connect(_on_mouse_entered.bind(button))


func _on_button_down(button: BaseButton) -> void:
	if not button.is_in_group(QUIET):
		click()


func _on_mouse_entered(button: BaseButton) -> void:
	if not button.disabled and not button.is_in_group(QUIET):
		hover()
