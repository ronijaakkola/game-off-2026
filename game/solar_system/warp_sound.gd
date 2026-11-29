class_name WarpSound
extends Node
## The sounds of the bus warping, which [SystemJump] plays: [member in_sound] as the bus
## leaves, and [member out_sound] as it comes out. Through a warp gate they follow each other
## as one ([method play_through]), the second starting over the first's tail. Both are timed
## in real time, as the music is, and pause with the game, as the animation does.

## How many beats of the music after [member in_sound] starts [member out_sound] does through
## a gate: nine sixteenths, so it covers the last two of the first one's eleven.
const OUT_AFTER_BEATS := 2.25

@export var in_sound: AudioStream
@export var out_sound: AudioStream
## Seconds of real time after the bus starts to turn that [member in_sound] starts, so it is
## still heard as the bus shifts out.
@export_range(0.0, 1.5, 0.05) var leave_delay := 0.4

# Their own players, not Audio.play_sfx: its players play on through a pause, and give a
# long sound up to the next that needs one.
var _in := AudioStreamPlayer.new()
var _out := AudioStreamPlayer.new()
# Waits to start the sounds of the bus leaving.
var _wait: Tween


func _ready() -> void:
	for player: AudioStreamPlayer in [_in, _out]:
		player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
		add_child(player)


## Plays the sound of the bus leaving, [member leave_delay] from now.
func play_in() -> void:
	_in.process_mode = Node.PROCESS_MODE_INHERIT
	if _wait:
		_wait.kill()
	_wait = create_tween().set_ignore_time_scale()
	_wait.tween_interval(leave_delay)
	_wait.tween_callback(_play.bind(_in, in_sound))


## Plays the sound of the bus coming out.
func play_out() -> void:
	_play(_out, out_sound)


## Plays both, as through a warp gate.
func play_through() -> void:
	play_in()
	_wait.tween_interval(OUT_AFTER_BEATS * 60.0 / Audio.MUSIC_BPM)
	_wait.tween_callback(play_out)


## Lets the leaving sound play on while the game is paused, as under a level's loading
## screen, rather than wait and finish after it.
func keep_in_playing() -> void:
	_in.process_mode = Node.PROCESS_MODE_ALWAYS


func _play(player: AudioStreamPlayer, sound: AudioStream) -> void:
	if not sound:
		return
	player.stream = sound
	player.volume_linear = Audio.get_clip_volume(sound)
	player.play()
