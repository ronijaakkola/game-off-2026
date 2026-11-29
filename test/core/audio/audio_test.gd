extends GdUnitTestSuite

const AudioScript := preload("res://core/audio/audio.gd")
const MUSIC := preload("res://ui/audio/bgm1.tres")
const SFX := preload("res://core/feedback/btn.ogg")
const OTHER_SFX := preload("res://game/bus/arrival.ogg")
const RINGTONE := preload("res://game/solar_system/ringtone.ogg")

var _audio: AudioScript


func before_test() -> void:
	_audio = auto_free(AudioScript.new())
	add_child(_audio)


func test_same_track_keeps_playing() -> void:
	_audio.play_music(MUSIC, 0.0)
	var first := _players_playing(MUSIC.intro)
	_audio.play_music(MUSIC, 0.0)
	await await_idle_frame()
	assert_array(_players_playing(MUSIC.intro)).has_size(1).contains_exactly(first)


func test_a_new_sfx_plays_even_when_many_are_playing() -> void:
	for i: int in 20:
		_audio.play_sfx(SFX)
	_audio.play_sfx(OTHER_SFX)
	assert_array(_players_playing(OTHER_SFX)).has_size(1)


func _players_playing(stream: AudioStream) -> Array[AudioStreamPlayer]:
	var playing: Array[AudioStreamPlayer] = []
	for player: AudioStreamPlayer in _audio.find_children("*", "AudioStreamPlayer", true, false):
		if player.playing and player.stream == stream:
			playing.append(player)
	return playing


# A name that isn't in the layout sends a player to Master and makes set_volume do nothing,
# both silently.
func test_every_bus_is_in_the_bus_layout() -> void:
	for bus: AudioScript.Bus in AudioScript.Bus.values():
		var bus_name: StringName = AudioScript.BUS_NAMES.get(bus, &"")
		var message := "%s has no bus in default_bus_layout.tres" % AudioScript.Bus.find_key(bus)
		(
			assert_int(AudioServer.get_bus_index(bus_name))
			. override_failure_message(message)
			. is_not_equal(-1)
		)


func test_set_volume_reaches_the_bus() -> void:
	var before := _audio.get_volume(AudioScript.Bus.MUSIC)
	_audio.set_volume(AudioScript.Bus.MUSIC, 0.3)
	var music := AudioServer.get_bus_index(&"Music")
	assert_float(AudioServer.get_bus_volume_linear(music)).is_equal_approx(0.3, 0.001)
	_audio.set_volume(AudioScript.Bus.MUSIC, before)


func test_a_sound_effect_plays_at_its_clip_level() -> void:
	_audio.play_sfx(RINGTONE)
	var playing := _players_playing(RINGTONE)
	assert_array(playing).has_size(1)
	assert_float(playing[0].volume_linear).is_equal_approx(ClipLevels.of(RINGTONE), 0.001)


func test_a_level_set_for_the_run_wins_over_the_table() -> void:
	_audio.set_clip_volume(RINGTONE, 1.7)
	assert_float(_audio.get_clip_volume(RINGTONE)).is_equal_approx(1.7, 0.001)
	_audio.set_clip_volume(RINGTONE, 9.0)
	assert_float(_audio.get_clip_volume(RINGTONE)).is_equal_approx(ClipLevels.MAX, 0.001)
	_audio.play_sfx(RINGTONE)
	assert_float(_players_playing(RINGTONE)[0].volume_linear).is_equal_approx(ClipLevels.MAX, 0.001)


func test_a_level_set_while_a_track_plays_changes_it_at_once() -> void:
	_audio.play_music(MUSIC, 0.0)
	await await_idle_frame()
	_audio.set_clip_volume(MUSIC, 0.4)
	assert_float(_players_playing(MUSIC.intro)[0].volume_linear).is_equal_approx(0.4, 0.001)
	assert_object(_audio.get_music()).is_same(MUSIC)


func test_a_beat_is_due_at_once_with_no_music() -> void:
	assert_float(_audio.seconds_to_beat()).is_equal(0.0)


func test_the_next_beat_is_less_than_a_beat_away_while_music_plays() -> void:
	_audio.play_music(MUSIC, 0.0)
	await await_idle_frame()
	var beat := 60.0 / AudioScript.MUSIC_BPM
	assert_float(_audio.seconds_to_beat()).is_between(0.0, beat)
	assert_float(_audio.seconds_to_beat(2.0)).is_between(0.0, beat * 2.0)


# The web's reading of a clip's position stays behind what is heard, so its beat comes sooner.
func test_the_next_beat_allows_for_a_position_read_behind() -> void:
	_audio.play_music(MUSIC, 0.0)
	await await_idle_frame()
	var beat := 60.0 / AudioScript.MUSIC_BPM
	_audio.position_lag = 0.0
	var as_read := _audio.seconds_to_beat()
	_audio.position_lag = 1.0
	var behind := _audio.seconds_to_beat()
	assert_float(fposmod(as_read - behind, beat)).is_equal_approx(fposmod(1.0, beat), 0.05)


# A web build fetches some tracks' files once it runs (MusicPack).
func test_a_track_whose_files_are_not_in_yet_starts_once_they_are() -> void:
	var track := _track_without_files()
	_audio.play_music(MUSIC, 0.0)
	_audio.play_music(track, 0.0)
	await await_idle_frame()
	await await_idle_frame()
	assert_object(_audio.get_music()).is_same(track)
	assert_array(_players_playing(MUSIC.intro)).is_empty()
	assert_float(_audio.get_music_time()).is_equal(0.0)
	_give_files(track)
	_audio._on_music_pack_loaded()
	assert_array(_players_playing(track.intro)).has_size(1)


func test_files_coming_in_leave_a_track_asked_for_since_playing() -> void:
	var track := _track_without_files()
	_audio.play_music(track, 0.0)
	_audio.play_music(MUSIC, 0.0)
	var playing := _players_playing(MUSIC.intro)
	_give_files(track)
	_audio._on_music_pack_loaded()
	await await_idle_frame()
	assert_object(_audio.get_music()).is_same(MUSIC)
	assert_array(_players_playing(MUSIC.intro)).contains_exactly(playing)


func test_files_coming_in_start_nothing_once_the_music_is_stopped() -> void:
	var track := _track_without_files()
	_audio.play_music(track, 0.0)
	_audio.stop_music(0.0)
	_give_files(track)
	_audio._on_music_pack_loaded()
	assert_array(_players_playing(track.intro)).is_empty()


func _track_without_files() -> SplitTrack:
	var track := SplitTrack.new()
	track.intro_path = "res://ui/audio/not_in_yet/intro.ogg"
	track.loop_path = "res://ui/audio/not_in_yet/loop.ogg"
	track.loop_point = MUSIC.loop_point
	return track


func _give_files(track: SplitTrack) -> void:
	track.intro_path = MUSIC.intro_path
	track.loop_path = MUSIC.loop_path
