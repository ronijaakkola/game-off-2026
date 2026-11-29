class_name MusicDeck
extends Node
## One of the two sides [code]Audio[/code] crossfades its music between. It plays one track:
## a clip, or a [SplitTrack], whose parts it starts together. The parts not heard play on
## silently, so changing between them is only a change of volume, with nothing to start in
## time: from the intros to the loops past the loop point, and between the plain version and
## the one with effects ([member fx]). Each part is heard at its version's level, as far as
## the track is faded in ([member gain]).

## A [SplitTrack]'s parts. A plain clip plays as the first.
enum Part { INTRO, FX_INTRO, LOOP, FX_LOOP }

## Seconds past a split track's loop point that its loops take over from its intros. They
## hold the same audio for a beat from that point, about 0.7 s, so near its middle there is
## room for a position read early or late.
const HAND_OVER_AFTER := 0.3

## How far the track is faded in, from 0 to 1.
var gain := 0.0:
	set(value):
		gain = value
		_apply()
## The track's level, and its version with effects'.
var level := 1.0:
	set(value):
		level = value
		_apply()
var fx_level := 1.0:
	set(value):
		fx_level = value
		_apply()
## How much of a track that has a version with effects is heard in it, from 0 to 1. The two
## are the same music, so their shares always add up to 1.
var fx := 0.0:
	set(value):
		fx = clampf(value, 0.0, 1.0)
		_apply()
## Seconds to add to a position read from a player, as [code]Audio.position_lag[/code].
var position_lag := 0.0

var _players: Array[AudioStreamPlayer] = []
# The split track playing, or null, and whether its loops have taken over.
var _split: SplitTrack
var _looped := false


func _init(bus: StringName) -> void:
	for i: int in Part.size():
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)


func _process(_delta: float) -> void:
	if not _split or _looped:
		return
	var intro := _players[Part.INTRO]
	if intro.playing and get_position() + position_lag < _split.loop_point + HAND_OVER_AFTER:
		return
	_looped = true
	_apply()
	intro.stop()
	_players[Part.FX_INTRO].stop()


## Starts [param track] from its top, silent and plain. A [SplitTrack]'s parts have to be
## decoded already on the web ([code]Audio.warm_up()[/code]), or each would start late by
## the time the ones after it take to decode.
func play(track: AudioStream) -> void:
	stop()
	_split = track as SplitTrack
	_looped = false
	var parts: Array[AudioStream] = [track]
	if _split:
		parts = _split.get_parts()
	for i: int in parts.size():
		_players[i].stream = parts[i]
	fx = 0.0
	gain = 0.0
	# No mix comes between the starts, so the parts are in step to the sample.
	AudioServer.lock()
	for i: int in parts.size():
		if parts[i]:
			_players[i].play()
	AudioServer.unlock()


func stop() -> void:
	_split = null
	for player: AudioStreamPlayer in _players:
		player.stop()


func is_playing() -> bool:
	return _get_heard().playing


## Seconds into the clip heard now, without [member position_lag]. A split track's loop is
## in step with the music's beats as its intro is.
func get_position() -> float:
	# A mix is not made every frame, so the position lags by the time since the last one.
	return _get_heard().get_playback_position() + AudioServer.get_time_since_last_mix()


## Seconds into the track as a whole: past a split track's end, it is back at its loop
## point.
func get_time() -> float:
	var position := get_position() + position_lag
	if not _split or not _looped:
		return position
	var from := _split.loop_point
	return from + fposmod(position - from, _split.loop.get_length())


## Moves the track playing to [param seconds] into it, a split track's parts together. On
## the web a clip played from partway loops back to there, not to its top
## (docs/web-constraints.md, Audio), until the track is started again.
func seek(seconds: float) -> void:
	if not is_playing():
		return
	if not _split:
		_players[Part.INTRO].play(seconds)
		return
	_looped = seconds >= _split.loop_point + HAND_OVER_AFTER
	# A loop is turned round to be in step with the track's own time, as far round as it goes.
	var in_loop := fposmod(seconds, _split.loop.get_length())
	AudioServer.lock()
	for part: int in Part.size():
		var player := _players[part]
		if not player.stream:
			continue
		if part == Part.LOOP or part == Part.FX_LOOP:
			player.play(in_loop)
		elif _looped:
			player.stop()
		else:
			player.play(seconds)
	AudioServer.unlock()
	_apply()


func _get_heard() -> AudioStreamPlayer:
	return _players[Part.LOOP if _split and _looped else Part.INTRO]


func _apply() -> void:
	if not _split:
		_players[Part.INTRO].volume_linear = gain * level
		return
	var effected := fx if _split.fx else 0.0
	for part: int in Part.size():
		var is_loop := part == Part.LOOP or part == Part.FX_LOOP
		var is_fx := part == Part.FX_INTRO or part == Part.FX_LOOP
		var heard := fx_level * effected if is_fx else level * (1.0 - effected)
		_players[part].volume_linear = gain * heard if is_loop == _looped else 0.0
