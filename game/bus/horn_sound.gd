class_name HornSound
extends Node
## The horn's sound: it holds for as long as the Honk key is down ([method press],
## [method release]), then its tail rings out. The web leaves a gap each time a looping clip
## comes round, and starts it again from its top (docs/web-constraints.md, Audio), so
## [constant HELD] doesn't loop: it is the horn's start, then one stretch of it over and
## over, cut to run on without a seam.

## Its level in the mixer is the tail's too.
const HELD := preload("res://game/bus/honk.ogg")
const TAIL := preload("res://game/bus/honk_tail/honk_tail.ogg")
## Let go sooner than this, the horn still sounds this long.
const MIN_SECONDS := 0.15
## What is held fades out over this as what takes over fades in. [constant TAIL] has its
## fade-in in the file, as long.
const CROSSFADE_SECONDS := 0.06
## Held this far into [constant HELD], near its end, a second player takes over from
## [constant LOOP_FROM], where the stretch that repeats starts.
const TAKE_OVER_AT := 8.4
const LOOP_FROM := 0.4985

# Two of each take turns, so one still dying away isn't cut off by the next.
var _held: Array[AudioStreamPlayer] = []
var _tails: Array[AudioStreamPlayer] = []
var _fades: Array[Tween] = [null, null]
var _current := 0
var _next_tail := 0
var _sounding := false
var _let_go := false
# When the horn was pressed, and when the held player now sounding was at its file's top.
var _pressed_at := 0
var _top_at := 0


func _ready() -> void:
	# It runs through a pause, to let go as one starts.
	process_mode = PROCESS_MODE_ALWAYS
	for i: int in 2:
		_held.append(_add_player(HELD))
		_tails.append(_add_player(TAIL))
	# Decoded now, so the first honk isn't late, nor its tail.
	Audio.warm_up(HELD)
	Audio.warm_up(TAIL)


# By the clock, as the sound plays.
func _process(_delta: float) -> void:
	if not _sounding:
		return
	if get_tree().paused:
		_let_go = true
	var now := Time.get_ticks_usec()
	if _let_go and now - _pressed_at >= MIN_SECONDS * 1_000_000.0:
		_ring_out()
	elif now - _top_at >= TAKE_OVER_AT * 1_000_000.0:
		_take_over(now)


func _notification(what: int) -> void:
	# The key's release may never arrive once the game isn't in front.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release()


## Starts the horn, which holds until [method release].
func press() -> void:
	if _sounding:
		_ring_out()
	_sounding = true
	_let_go = false
	_pressed_at = Time.get_ticks_usec()
	_top_at = _pressed_at
	_current = 1 - _current
	_stop_fade(_current)
	_held[_current].volume_linear = Audio.get_clip_volume(HELD)
	_held[_current].play()


## Lets the horn go: its tail rings out, no sooner than [constant MIN_SECONDS] after it
## started.
func release() -> void:
	_let_go = true


func _ring_out() -> void:
	_sounding = false
	_fade_out(_current)
	_next_tail = 1 - _next_tail
	_tails[_next_tail].volume_linear = Audio.get_clip_volume(HELD)
	_tails[_next_tail].play()


# A clip played once may start partway in on the web too (docs/web-constraints.md, Audio).
func _take_over(now: int) -> void:
	_fade_out(_current)
	_current = 1 - _current
	_stop_fade(_current)
	var player := _held[_current]
	player.volume_linear = 0.0
	player.play(LOOP_FROM)
	_top_at = now - roundi(LOOP_FROM * 1_000_000.0)
	var tween := create_tween().set_ignore_time_scale()
	var level := Audio.get_clip_volume(HELD)
	var fade := tween.tween_property(player, ^"volume_linear", level, CROSSFADE_SECONDS)
	fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fades[_current] = tween


# With the fade-in over it, as a quarter wave each way, the level stays even.
func _fade_out(index: int) -> void:
	_stop_fade(index)
	var tween := create_tween().set_ignore_time_scale()
	var fade := tween.tween_property(_held[index], ^"volume_linear", 0.0, CROSSFADE_SECONDS)
	fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_held[index].stop)
	_fades[index] = tween


# A fade still under way on a player would turn what it plays next up or down, or stop it.
func _stop_fade(index: int) -> void:
	if _fades[index]:
		_fades[index].kill()


func _add_player(sound: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
	player.stream = sound
	add_child(player)
	return player
