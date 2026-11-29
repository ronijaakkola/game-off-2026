extends GdUnitTestSuite

const ARRIVAL_PATH := "game/bus/arrival.ogg"
const BG := preload("res://ui/audio/bgm1.tres")
const RINGTONE := preload("res://game/solar_system/ringtone.ogg")
const ARRIVAL := preload("res://game/bus/arrival.ogg")


# The mixer's edits last the run, so a test puts back what it moved.
func after_test() -> void:
	for path: String in ClipLevels.LEVELS:
		Audio.set_clip_volume(load("res://" + path), ClipLevels.LEVELS[path])
	for voice: Voice in VoiceSpeaker.VOICES.values():
		voice.volume = (
			(
				ResourceLoader.load(voice.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE)
				as Voice
			)
			. volume
		)


func test_the_mixer_lists_every_clip_but_the_voices() -> void:
	var runner := scene_runner("res://ui/mixer/mixer.tscn")
	var rows: Array[Node] = runner.scene().find_children("*", "MixerRow", true, false)
	assert_int(rows.size()).is_equal(ClipFinder.find().size())
	assert_array(ClipFinder.find()).contains([ARRIVAL_PATH, "ui/audio/bgm1.tres"])
	for path: String in ClipFinder.find():
		(
			assert_bool(path.begins_with("game/transmissions/voice/"))
			. override_failure_message(path)
			. is_false()
		)


func test_music_is_a_track_and_a_ringtone_is_a_loop() -> void:
	assert_bool(ClipFinder.is_track(BG)).is_true()
	assert_bool(ClipFinder.is_track(RINGTONE)).is_false()
	assert_bool(ClipFinder.loops(RINGTONE)).is_true()
	assert_bool(ClipFinder.loops(ARRIVAL)).is_false()


func test_setting_a_level_changes_how_loud_the_clip_plays_and_what_copy_gives() -> void:
	var runner := scene_runner("res://ui/mixer/mixer.tscn")
	var mixer := runner.scene() as Mixer
	var row: MixerRow
	for candidate: MixerRow in runner.scene().find_children("*", "MixerRow", true, false):
		if candidate.path == ARRIVAL_PATH:
			row = candidate
	assert_bool(row.is_edited()).is_false()
	(row.find_child("Level") as LevelControl)._take(1.35)
	assert_float(Audio.get_clip_volume(ARRIVAL)).is_equal_approx(1.35, 0.001)
	assert_bool(row.is_edited()).is_true()
	assert_str(mixer.table_text()).contains('\t"%s": 1.35,' % ARRIVAL_PATH)
	row.reset()
	assert_float(Audio.get_clip_volume(ARRIVAL)).is_equal_approx(ClipLevels.of(ARRIVAL), 0.001)
	assert_bool(row.is_edited()).is_false()


func test_copy_keeps_a_clip_in_the_table_that_the_build_left_out() -> void:
	var runner := scene_runner("res://ui/mixer/mixer.tscn")
	var mixer := runner.scene() as Mixer
	# As in a pack without the clip: the mixer found no row for it.
	for row: MixerRow in mixer._rows.duplicate():
		if row.path == ARRIVAL_PATH:
			mixer._rows.erase(row)
	var level := Mixer.level_text(ClipLevels.LEVELS[ARRIVAL_PATH])
	assert_str(mixer.table_text()).contains('\t"%s": %s,' % [ARRIVAL_PATH, level])


func test_a_voice_level_goes_to_its_voice_and_into_copy() -> void:
	var runner := scene_runner("res://ui/mixer/mixer.tscn")
	var mixer := runner.scene() as Mixer
	var voice: MixerVoice = runner.scene().find_children("*", "MixerVoice", true, false)[0]
	(voice.find_child("Level") as LevelControl)._take(1.5)
	assert_float(voice.voice.volume).is_equal_approx(1.5, 0.001)
	assert_bool(voice.is_edited()).is_true()
	assert_str(mixer.table_text()).contains("volume = 1.5")
	voice.reset()
	assert_bool(voice.is_edited()).is_false()


func test_a_level_is_written_with_a_point_and_two_places_at_most() -> void:
	assert_str(Mixer.level_text(1.0)).is_equal("1.0")
	assert_str(Mixer.level_text(0.8)).is_equal("0.8")
	assert_str(Mixer.level_text(0.333)).is_equal("0.33")
	assert_str(Mixer.level_text(2.0)).is_equal("2.0")


func test_a_volume_set_to_zero_in_settings_is_warned_of() -> void:
	var music := Settings.music_volume
	Settings.music_volume = 0.0
	var runner := scene_runner("res://ui/mixer/mixer.tscn")
	var warning := runner.find_child("Silenced") as Label
	assert_bool(warning.visible).is_true()
	assert_str(warning.text).contains("Music")
	Settings.music_volume = 0.6
	assert_array(Mixer.silenced_volumes()).is_empty()
	Settings.music_volume = music
