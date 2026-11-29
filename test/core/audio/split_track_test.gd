extends GdUnitTestSuite

const TRACKS := "res://ui/audio/"


# A track names its clips by path, which nothing else checks: a clip moved or renamed would
# leave its track silent, with no error.
func test_every_track_finds_its_clips() -> void:
	var tracks := 0
	for file: String in ResourceLoader.list_directory(TRACKS):
		var track := load(TRACKS + file) as SplitTrack if file.ends_with(".tres") else null
		if not track:
			continue
		tracks += 1
		var message := "%s names a clip that isn't there" % file
		assert_bool(track.has_files()).override_failure_message(message).is_true()
		assert_object(track.intro).override_failure_message(message).is_not_null()
		assert_object(track.loop).override_failure_message(message).is_not_null()
		assert_float(track.get_length()).is_greater(track.loop_point)
	assert_int(tracks).is_greater(0)


func test_a_track_whose_files_are_not_in_has_no_clips() -> void:
	var track := SplitTrack.new()
	track.intro_path = "res://ui/audio/not_in_yet/intro.ogg"
	track.loop_path = "res://ui/audio/not_in_yet/loop.ogg"
	track.loop_point = 4.0
	assert_bool(track.has_files()).is_false()
	assert_object(track.intro).is_null()
	assert_array(track.get_parts()).contains_exactly([null, null, null, null])
	assert_float(track.get_length()).is_equal(0.0)
