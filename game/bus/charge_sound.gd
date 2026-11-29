class_name ChargeSound
extends Node
## The frameshift drive's charge, heard while the player holds the Frameshift key. It starts
## partway in, as far as the charge still needed says, so its height comes as the drive is
## charged, and its tail rings on as the bus leaves. Let go, the key cleared or the game
## paused, it fades out; held again, it starts at what is left by then. [member sounds] are
## one sound stretched to the lengths a charge can take, and the one nearest the charge
## under way plays. A clip played once may start partway in on the web too
## (docs/web-constraints.md, Audio).

const FADE_IN_SECONDS := 0.03
const FADE_OUT_SECONDS := 0.1
## With less than this left to charge, in seconds by the clock, only the tail is left of a
## sound, so none starts: the drive is charged and the bus waits for whoever is boarding.
const MIN_LEFT := 0.02

## The versions, and for each the seconds into it at which the charge is complete: a whole
## charge's length by the clock. The first one's level in the mixer is them all's.
@export var sounds: Array[AudioStream] = []
@export var full_at: Array[float] = []
@export var bus: FrameshiftBus

# Two take turns, so one still fading out isn't cut off by the next.
var _players: Array[AudioStreamPlayer] = []
var _fades: Array[Tween] = [null, null]
var _current := 0
var _charging := false


func _ready() -> void:
	# It runs through a pause, to fade out as one starts.
	process_mode = PROCESS_MODE_ALWAYS
	for i: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
		add_child(player)
		_players.append(player)
	# Decoded now, so the first charge isn't late.
	for sound: AudioStream in sounds:
		Audio.warm_up(sound)


func _process(_delta: float) -> void:
	var charging := (
		bus != null
		and bus.can_process()
		and bus.state == FrameshiftBus.State.CHARGING
		and bus.frameshift_held
	)
	if charging == _charging:
		return
	_charging = charging
	if charging:
		_start()
	elif not (bus.can_process() and bus.state == FrameshiftBus.State.FLYING):
		# The bus leaving lets the tail ring. Anything else cuts the charge short.
		_fade(_current, 0.0, FADE_OUT_SECONDS).tween_callback(_players[_current].stop)


func _start() -> void:
	var drive := bus.drive
	# The drive counts in the game's seconds, and the sound plays by the clock.
	var left := drive.get_time_left() / Engine.time_scale
	if sounds.is_empty() or left < MIN_LEFT:
		return
	var whole := drive.warm_charge_time if drive.is_warm_charge() else drive.charge_time
	var nearest := _nearest(whole / Engine.time_scale)
	_current = 1 - _current
	var player := _players[_current]
	player.stream = sounds[nearest]
	player.volume_linear = 0.0
	player.play(maxf(full_at[nearest] - left, 0.0))
	_fade(_current, Audio.get_clip_volume(sounds[0]), FADE_IN_SECONDS)


# The version whose whole charge is nearest [param seconds] long.
func _nearest(seconds: float) -> int:
	var nearest := 0
	for i: int in sounds.size():
		if absf(full_at[i] - seconds) < absf(full_at[nearest] - seconds):
			nearest = i
	return nearest


# A newer fade replaces an older one on the same player. By the clock, as the sound is.
func _fade(index: int, to: float, seconds: float) -> Tween:
	if _fades[index]:
		_fades[index].kill()
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(_players[index], ^"volume_linear", to, seconds)
	_fades[index] = tween
	return tween
