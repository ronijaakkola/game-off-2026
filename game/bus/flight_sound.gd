class_name FlightSound
extends Node
## The bus's flying sound: [member sound] fades in as the bus starts to fly and fades out when
## it stops, in time with the music, always at its own pitch and speed.
## The clip is a whole number of the music's beats long ([constant Audio.MUSIC_BPM]). It loops
## all along, and flying only turns it up: while it is silent it starts again from its top each
## time the music comes round to as many beats, so it is in time as it fades in. Nothing seeks
## it, or starts it again while it is heard (docs/web-constraints.md, Audio). A pause, or what
## it follows being switched off, fades it out as a landing does. [TowSound] plays the tow
## ship's the same way.

## The clip, a whole number of beats long. Its import loops it.
@export var sound: AudioStream
## The bus whose flight it follows.
@export var bus: FrameshiftBus
## Seconds the sound takes to fade in as the bus starts to fly, and to fade out as it stops.
@export_range(0.0, 2.0, 0.01) var fade_in_seconds := 0.5
@export_range(0.0, 2.0, 0.01) var fade_out_seconds := 0.5

var _player: AudioStreamPlayer
var _flying := false
var _fade: Tween
# Seconds there were last frame to the music's next start of the clip.
var _to_start := INF


func _ready() -> void:
	# It runs through a pause, to stay in time with the music, which plays on.
	process_mode = PROCESS_MODE_ALWAYS
	# Its own player, not Audio.play_sfx: it runs for as long as this does, turned up and down.
	_player = AudioStreamPlayer.new()
	_player.stream = sound
	_player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
	_player.volume_linear = 0.0
	add_child(_player)


func _process(_delta: float) -> void:
	if not sound:
		return
	_keep_time()
	# Wanted before the clip has started, it fades in as it does.
	var flying := _should_play() and _player.playing
	if flying != _flying:
		_set_flying(flying)


## Whether the sound is meant to be heard now. It fades out after.
func is_flying() -> bool:
	return _flying


# Whether what it follows is flying now, and neither paused nor switched off. A bus under
# tow isn't flying itself: only the tow ship is heard.
func _should_play() -> bool:
	return (
		bus != null
		and bus.can_process()
		and bus.state == FrameshiftBus.State.FLYING
		and not bus.is_towing()
	)


# Starts the clip from its top as the music comes round to it, if it is silent, which takes up
# whatever it has drifted. With no music there is no time to keep: it starts as it's wanted.
func _keep_time() -> void:
	var length := sound.get_length()
	var to_start := Audio.seconds_to_beat(roundf(length * Audio.MUSIC_BPM / 60.0))
	# The count jumps back up as a start passes. A small rise is the reading's own jitter.
	var came_round := to_start - _to_start > length / 2.0
	_to_start = to_start
	if _flying or _player.volume_linear > 0.0:
		return
	if came_round or (not Audio.get_music() and _should_play()):
		_player.play()


# Fades the sound in or out, from wherever a fade before has it.
func _set_flying(flying: bool) -> void:
	_flying = flying
	if _fade:
		_fade.kill()
	var volume := Audio.get_clip_volume(sound) if flying else 0.0
	_fade = create_tween()
	_fade.tween_property(
		_player, ^"volume_linear", volume, fade_in_seconds if flying else fade_out_seconds
	)
