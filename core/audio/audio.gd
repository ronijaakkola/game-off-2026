extends Node
## Music and sound effects. Music crossfades between two decks ([MusicDeck]), one track at a
## time.
## Sound effects take turns on a pool of players. It processes always, so music keeps
## playing while the game is paused. It owns the mixer's buses: code names a bus as an
## [enum Bus], never by its name. The music plays on the Muffle bus, which feeds Music:
## [method muffle_music] eases a low-pass filter and a duck in on it, so the Music volume
## stays the player's setting. [method set_view_muffle] sets a second muffle that the caller
## moves itself, as the star chart does with its zoom; the deeper of the two is heard.
## A track whose files a web build is still fetching ([MusicPack]) starts once they
## are in, if it is still the one asked for; until then no music plays.

## The buses in core/audio/default_bus_layout.tres.
enum Bus { MASTER, MUSIC, SFX, MUFFLE }

const SFX_PLAYERS := 8
## Each [enum Bus]'s name in default_bus_layout.tres. Set an AudioStreamPlayer's bus from it:
## [code]player.bus = Audio.BUS_NAMES[Audio.Bus.SFX][/code].
const BUS_NAMES: Dictionary[Bus, StringName] = {
	Bus.MASTER: &"Master",
	Bus.MUSIC: &"Music",
	Bus.SFX: &"SFX",
	Bus.MUFFLE: &"Muffle",
}
## The muffle's low-pass cutoff when off and fully on, in hertz, and how loud the music
## stays fully muffled. Web audio has no bus effects, so on the web only the duck is heard.
const OPEN_CUTOFF := 20000.0
const MUFFLED_CUTOFF := 700.0
const MUFFLED_VOLUME := 0.6
## Seconds the muffle takes to come in and to go.
const MUFFLE_IN_SECONDS := 0.4
const MUFFLE_OUT_SECONDS := 0.6
## The music's tempo, in beats a minute, for sounds that land on its beat.
const MUSIC_BPM := 88.0
## Seconds the web's reading of a clip's position stays behind what is heard, after its first
## second (docs/web-constraints.md, Audio).
const WEB_POSITION_LAG := 1.0

## Seconds [method seconds_to_beat] adds to the position it reads:
## [constant WEB_POSITION_LAG] on the web, nothing elsewhere.
var position_lag := WEB_POSITION_LAG if OS.has_feature("web") else 0.0

var _decks: Array[MusicDeck] = []
var _music_tweens: Array[Tween] = [null, null]
var _current := 0
var _music: AudioStream
# Whether the track asked for waits for its files, and the fade it was asked for with.
var _awaiting := false
var _awaited_fade := 0.0
# Levels the mixer has set this run, by the clip's path, over the table in ClipLevels.
var _levels: Dictionary[String, float] = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx := 0
# How muffled the music is, from 0 to 1, and the one tween that moves it.
var _muffle := 0.0
var _muffling: Tween
# The muffle set_view_muffle holds, from 0 to 1.
var _view_muffle := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i: int in 2:
		var deck := MusicDeck.new(BUS_NAMES[Bus.MUFFLE])
		add_child(deck)
		_decks.append(deck)
	for i: int in SFX_PLAYERS:
		_sfx_players.append(_add_player(Bus.SFX))
	add_child(MusicPack.new(_on_music_pack_loaded))


## Crossfades to [param stream] over [param fade] seconds. Asking for the track
## that's already playing does nothing.
func play_music(stream: AudioStream, fade := 1.0) -> void:
	if stream == _music:
		return
	_music = stream
	_fade_out(_current, fade)
	_awaiting = stream is SplitTrack and not (stream as SplitTrack).has_files()
	_awaited_fade = fade
	if not _awaiting:
		_start(stream, fade)


## Decodes [param stream] now, so its first play doesn't stall. The web build plays a clip
## as a sample, and the first play of one decodes all of it in a single step on the one
## thread: about a third of a second for a minute of music, which a moving screen shows as
## a hitch. Call it where a stall doesn't show, as a scene loads. It does nothing for a clip
## already decoded, nor off the web, where clips decode as they play.
func warm_up(stream: AudioStream) -> void:
	if stream == null or not OS.has_feature("web"):
		return
	if stream is SplitTrack:
		for part: AudioStream in (stream as SplitTrack).get_parts():
			warm_up(part)
		return
	if not AudioServer.is_stream_registered_as_sample(stream):
		AudioServer.register_stream_as_sample(stream)


## Seconds until the music's next beat, or the next [param beats]th beat of it (0.5 for every
## half beat, 2 for every other). 0 when no music is playing, so a sound meant to land on
## the beat plays at once. The music is on a grid from the start of its file, which its
## loop keeps ([constant MUSIC_BPM]).
func seconds_to_beat(beats := 1.0) -> float:
	var deck := _decks[_current]
	if not deck.is_playing():
		return 0.0
	var step := 60.0 / MUSIC_BPM * beats
	return fposmod(-(deck.get_position() + position_lag), step)


## Sets how much of the track playing is heard in its version with effects, from 0 to 1, at
## once: the caller eases it. Only a [SplitTrack] has one, and each track starts plain.
func set_music_fx(amount: float) -> void:
	_decks[_current].fx = amount


## What [method set_music_fx] holds for the track playing.
func get_music_fx() -> float:
	return _decks[_current].fx


## Seconds into the track playing, as a whole ([method MusicDeck.get_time]): 0 with none.
func get_music_time() -> float:
	return _decks[_current].get_time() if _music and not _awaiting else 0.0


## Moves the track playing to [param seconds] into it, for the mixer. On the web it then
## loops wrong until it is started again ([method MusicDeck.seek]).
func seek_music(seconds: float) -> void:
	if _music and not _awaiting:
		_decks[_current].seek(clampf(seconds, 0.0, _music.get_length() - 0.05))


## Fades the music out over [param fade] seconds.
func stop_music(fade := 1.0) -> void:
	_music = null
	_awaiting = false
	_fade_out(_current, fade)


## Eases the music into sounding muffled, as if heard through a wall, or back out of it,
## from wherever it is, so it never snaps.
func muffle_music(muffled: bool) -> void:
	if _muffling:
		_muffling.kill()
	_muffling = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var seconds := MUFFLE_IN_SECONDS if muffled else MUFFLE_OUT_SECONDS
	_muffling.tween_method(_set_muffle, _muffle, 1.0 if muffled else 0.0, seconds)


## How muffled [method muffle_music] has made the music, from 0 (clear) to 1 (fully
## muffled), whatever [method set_view_muffle] holds.
func get_muffle() -> float:
	return _muffle


## Muffles the music by [param amount], from 0 (clear) to 1 (as fully as
## [method muffle_music] does), at once: the caller eases it. It stands apart from
## [method muffle_music], so a call closing doesn't clear it; the deeper of the two is heard.
func set_view_muffle(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	# Called every frame with the chart closed, so it leaves the mixer alone when nothing moves.
	if amount == _view_muffle:
		return
	_view_muffle = amount
	_apply_muffle()


## What [method set_view_muffle] holds.
func get_view_muffle() -> float:
	return _view_muffle


## How loud [param stream] plays, as a multiple of how it was recorded: 1 as recorded, up to
## [constant ClipLevels.MAX]. Its default in [ClipLevels], or what the mixer has set it to
## since the game started. A sound that makes its own player sets that player's volume to
## this; [method play_music] and [method play_sfx] do it themselves.
func get_clip_volume(stream: AudioStream) -> float:
	if stream and _levels.has(stream.resource_path):
		return _levels[stream.resource_path]
	return ClipLevels.of(stream)


## Sets how loud [param stream] plays from now until the game closes, which is how the mixer
## tries levels. A track already playing changes at once. Nothing is saved: the defaults
## are the table in [ClipLevels].
func set_clip_volume(stream: AudioStream, level: float) -> void:
	_levels[stream.resource_path] = clampf(level, 0.0, ClipLevels.MAX)
	var split := _music as SplitTrack
	if _awaiting:
		return
	if stream == _music or (split and stream == split.fx):
		if _music_tweens[_current]:
			_music_tweens[_current].kill()
		_set_levels(_decks[_current], _music)
		_decks[_current].gain = 1.0


## The track playing, or null.
func get_music() -> AudioStream:
	return _music


## Plays [param stream] once at its [method get_clip_volume] times [param volume_scale], its
## pitch varied at random by up to [param pitch_jitter] (0.1 is ±10%). With every player busy,
## the oldest sound is cut off.
func play_sfx(stream: AudioStream, pitch_jitter := 0.0, volume_scale := 1.0) -> void:
	var player := _sfx_players[_next_sfx]
	_next_sfx = (_next_sfx + 1) % SFX_PLAYERS
	player.stream = stream
	player.volume_linear = get_clip_volume(stream) * volume_scale
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


## Sets [param bus]'s volume, from 0.0 (silent) to 1.0 (as mixed).
func set_volume(bus: Bus, linear: float) -> void:
	AudioServer.set_bus_volume_linear(_index(bus), linear)


## [param bus]'s volume, from 0.0 (silent) to 1.0 (as mixed).
func get_volume(bus: Bus) -> float:
	return AudioServer.get_bus_volume_linear(_index(bus))


# Starts [param stream] on the deck that isn't fading out.
func _start(stream: AudioStream, fade: float) -> void:
	_current = 1 - _current
	# Before any of them starts, so they start together.
	if stream is SplitTrack:
		warm_up(stream)
	var deck := _decks[_current]
	deck.position_lag = position_lag
	deck.play(stream)
	_set_levels(deck, stream)
	_fade(_current, 1.0, fade)


func _on_music_pack_loaded() -> void:
	if _awaiting and (_music as SplitTrack).has_files():
		_awaiting = false
		_start(_music, _awaited_fade)


func _set_muffle(amount: float) -> void:
	_muffle = amount
	_apply_muffle()


# The cutoff moves in octaves, as the ear hears pitch, so it closes evenly.
func _apply_muffle() -> void:
	var amount := maxf(_muffle, _view_muffle)
	var bus := _index(Bus.MUFFLE)
	var filter := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	filter.cutoff_hz = exp(lerpf(log(OPEN_CUTOFF), log(MUFFLED_CUTOFF), amount))
	AudioServer.set_bus_volume_linear(bus, lerpf(1.0, MUFFLED_VOLUME, amount))


func _index(bus: Bus) -> int:
	return AudioServer.get_bus_index(BUS_NAMES[bus])


func _add_player(bus: Bus) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = BUS_NAMES[bus]
	add_child(player)
	return player


func _set_levels(deck: MusicDeck, track: AudioStream) -> void:
	deck.level = get_clip_volume(track)
	var split := track as SplitTrack
	if split and split.fx:
		deck.fx_level = get_clip_volume(split.fx)


func _fade(index: int, to: float, duration: float) -> Tween:
	# A newer fade replaces an older one on the same player, so a stale fade-out
	# can't stop a track that has started again.
	if _music_tweens[index]:
		_music_tweens[index].kill()
	var tween := create_tween()
	tween.tween_property(_decks[index], "gain", to, duration)
	_music_tweens[index] = tween
	return tween


func _fade_out(index: int, duration: float) -> void:
	_fade(index, 0.0, duration).tween_callback(_decks[index].stop)
