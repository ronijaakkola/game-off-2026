class_name HeatSiren
extends Node
## The siren as the bus nears overheating, louder the nearer it comes: [constant SOUND], a
## one-shot, again on each of the music's beats, its tail ringing over the next. It is silent
## up to [constant START_SHARE] of the way from the temperature the bus rests at to the one it
## overheats at, and from there its volume rises evenly, to the clip's level as it overheats.
## Overheated, it fades out at once, which leaves the overheat's own sound. It pauses with
## the game.

const SOUND := preload("res://game/solar_system/heat_siren.ogg")
const START_SHARE := 0.5
## How often it sounds, in beats of the music's tempo ([constant Audio.MUSIC_BPM]).
const EVERY_BEATS := 1.0
## The fastest its volume moves: seconds from silent to full, or back.
const FADE_SECONDS := 0.15
## The soonest and the latest it sounds again, as shares of its pace ([method is_due]).
const SOONEST := 0.5
const LATEST := 1.6

## The temperature it follows. Set it before the siren is in the tree.
var temperature: BusTemperature

# Two players take turns, so a tail rings on as the next sounds.
var _players: Array[AudioStreamPlayer] = []
var _next := 0
# The share of the clip's level it plays at now, from 0 to 1.
var _share := 0.0
# Seconds there were last frame to the music's next beat, and seconds since it last sounded,
# which keeps the pace with no music.
var _to_beat := INF
var _since := 0.0


func _ready() -> void:
	for i: int in 2:
		var player := AudioStreamPlayer.new()
		player.stream = SOUND
		player.bus = Audio.BUS_NAMES[Audio.Bus.SFX]
		add_child(player)
		_players.append(player)
	# Decoded now, so the first isn't late.
	Audio.warm_up(SOUND)


func _process(delta: float) -> void:
	_share = move_toward(_share, get_loudness(), delta / FADE_SECONDS)
	for player: AudioStreamPlayer in _players:
		player.volume_linear = Audio.get_clip_volume(SOUND) * _share
	var period := 60.0 / Audio.MUSIC_BPM * EVERY_BEATS
	var to_beat := Audio.seconds_to_beat(EVERY_BEATS)
	# The count jumps back up as a beat passes. A small rise is the reading's own jitter.
	var came_round := to_beat - _to_beat > period / 2.0
	_to_beat = to_beat
	if _share <= 0.0:
		# Ready for the next beat, with none counted as missed while silent.
		_since = period * SOONEST
		return
	# By the clock, as the sound plays, whatever pace the game runs at.
	_since += delta / maxf(Engine.time_scale, 0.01)
	if is_due(came_round if Audio.get_music() else _since >= period, _since):
		_sound()


## Whether it sounds now, [param on_beat] or not, [param since] seconds after it last did.
## No sooner than [constant SOONEST] of its pace after the last, so a beat the music's
## position reads twice, going back over it, sounds once; and no later than
## [constant LATEST] of it, so a beat that is never read leaves no hole.
static func is_due(on_beat: bool, since: float) -> bool:
	var period := 60.0 / Audio.MUSIC_BPM * EVERY_BEATS
	return (on_beat and since >= period * SOONEST) or since >= period * LATEST


## How loud the temperature asks it to be now, as a share of the clip's level: 0 silent, 1 as
## the bus overheats.
func get_loudness() -> float:
	if not temperature or temperature.is_cooling():
		return 0.0
	var top := temperature.overheat_temperature
	var start := lerpf(temperature.rest_temperature, top, START_SHARE)
	return clampf(inverse_lerp(start, top, temperature.temperature), 0.0, 1.0)


func _sound() -> void:
	_since = 0.0
	_players[_next].play()
	_next = 1 - _next
