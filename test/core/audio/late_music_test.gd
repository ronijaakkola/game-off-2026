extends GdUnitTestSuite

const HERE := "res://ui/audio/bgm1.tres"
## A track's file as the test writes it once "the pack has come".
const FOLDER := "user://late_music_test"
const LATE := FOLDER + "/late.tres"
## A track that names a part the game doesn't hold, as a late track does in the first pack.
const BROKEN := FOLDER + "/broken.tres"
const BROKEN_TEXT := """[gd_resource type="AudioStreamRandomizer" format=3]

[ext_resource type="AudioStream" path="%s/missing_part.tres" id="1_part"]

[resource]
streams_count = 1
stream_0/stream = ExtResource("1_part")
"""

var _late: LateMusic
# What it has played: each a [track, fade].
var _played: Array[Array] = []


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_played.clear()
	_late = auto_free(
		LateMusic.new(func(track: AudioStream, fade: float) -> void: _played.append([track, fade]))
	)
	add_child(_late)
	# As in the itch.io build while its second pack is on its way.
	_late._here = false


func after_test() -> void:
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func test_a_track_that_is_here_plays_at_once() -> void:
	_late.play(HERE, 2.0)

	assert_array(_played).has_size(1)
	assert_str((_played[0][0] as AudioStream).resource_path).is_equal(HERE)
	assert_float(_played[0][1]).is_equal(2.0)
	assert_bool(_late.is_awaited()).is_false()


func test_a_track_that_has_not_come_plays_as_it_comes() -> void:
	_late.play(LATE, 2.0)
	assert_array(_played).is_empty()
	assert_bool(_late.is_awaited()).is_true()

	_come()

	assert_array(_played).has_size(1)
	assert_str((_played[0][0] as AudioStream).resource_path).is_equal(LATE)
	assert_float(_played[0][1]).is_equal(2.0)
	assert_bool(_late.is_awaited()).is_false()


func test_a_track_asked_for_twice_is_the_same_one() -> void:
	_late.play(HERE)
	_late.play(HERE)

	assert_object(_played[1][0]).is_same(_played[0][0])


func test_a_forgotten_track_does_not_play_as_it_comes() -> void:
	_late.play(LATE)
	_late.forget()
	assert_bool(_late.is_awaited()).is_false()

	_come()

	assert_array(_played).is_empty()


func test_an_expected_track_is_waited_for_but_not_played() -> void:
	_late.expect(LATE)
	assert_bool(_late.is_awaited()).is_true()

	_come()

	assert_array(_played).is_empty()
	assert_bool(_late.is_awaited()).is_false()


func test_expecting_a_track_that_is_here_waits_for_nothing() -> void:
	_late.expect(HERE)

	assert_bool(_late.is_awaited()).is_false()


func test_a_fetch_that_keeps_failing_is_no_longer_waited_for_but_still_plays() -> void:
	_late._retry = Timer.new()
	_late.add_child(_late._retry)
	_late.play(LATE)
	for i: int in LateMusic.QUICK_TRIES:
		assert_bool(_late.is_awaited()).is_true()
		_late._fail()
	_late._retry.stop()
	assert_bool(_late.is_awaited()).is_false()

	_come()

	assert_array(_played).has_size(1)


func test_a_track_missing_a_part_has_not_come() -> void:
	var file := FileAccess.open(BROKEN, FileAccess.WRITE)
	file.store_string(BROKEN_TEXT % FOLDER)
	file.close()

	_late.play(BROKEN)

	assert_array(_played).is_empty()
	assert_bool(_late.is_awaited()).is_true()


# The pack comes: the late track is among the game's files.
func _come() -> void:
	ResourceSaver.save(AudioStreamWAV.new(), LATE)
	_late._arrive()
