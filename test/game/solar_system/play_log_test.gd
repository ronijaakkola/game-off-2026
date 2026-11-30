extends GdUnitTestSuite
## The play log: it tells the signal bus a checkpoint each minute of play, with how the run
## stands, counts the level's clock over a save, and tells a promotion as the level done.

const SCENE := "res://game/solar_system/solar_system.tscn"

var _checkpoints: Array[Array] = []
var _completed: Array[Array] = []


func before_test() -> void:
	_checkpoints.clear()
	_completed.clear()
	Events.level_checkpoint_reached.connect(_on_checkpoint)
	Events.level_completed.connect(_on_completed)


func after_test() -> void:
	Events.level_checkpoint_reached.disconnect(_on_checkpoint)
	Events.level_completed.disconnect(_on_completed)


func test_a_minute_of_play_is_a_checkpoint_with_how_the_run_stands() -> void:
	var runner := scene_runner(SCENE)
	var log := runner.find_child("PlayLog") as PlayLog
	log.load_save({"seconds": 59.9, "deliveries": 4})

	await runner.simulate_frames(30)

	assert_array(_checkpoints).has_size(1)
	assert_int(_checkpoints[0][0]).is_equal(1)
	assert_int(_checkpoints[0][1]).is_equal(1)
	var stats: Dictionary = _checkpoints[0][2]
	assert_int(stats["deliveries"]).is_equal(4)
	assert_bool(stats["promoted"]).is_false()
	assert_float(log.to_save()["seconds"]).is_greater(60.0)


func test_the_clock_holds_while_the_game_is_paused() -> void:
	var runner := scene_runner(SCENE)
	var log := runner.find_child("PlayLog") as PlayLog
	await runner.simulate_frames(2)
	get_tree().paused = true
	var seconds := log.get_seconds()

	await runner.simulate_frames(10)
	get_tree().paused = false

	assert_float(log.get_seconds()).is_equal(seconds)


func test_a_promotion_is_the_level_done() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	(runner.find_child("StarMap") as StarMap).promote()

	assert_array(_completed).has_size(1)
	assert_int(_completed[0][0]).is_equal(1)
	assert_bool((_completed[0][2] as Dictionary)["promoted"]).is_true()


func test_requests_are_counted_by_who_served_them_and_kept_over_a_save() -> void:
	var runner := scene_runner(SCENE)
	var log := runner.find_child("PlayLog") as PlayLog
	var cabin := runner.find_child("Cabin") as Cabin
	await runner.simulate_frames(2)

	cabin.request_served.emit(null, RequestServing.Server.PLAYER, 4.0)
	cabin.request_served.emit(null, RequestServing.Server.STATION, 8.0)
	cabin.request_left_open.emit(null)
	# A save is JSON, which gives numbers and keys back as it likes.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(log.to_save()))
	log.load_save(saved)

	var stats := log.get_stats()
	assert_int(stats["requests_player"]).is_equal(1)
	assert_int(stats["requests_amenity"]).is_equal(0)
	assert_int(stats["requests_station"]).is_equal(1)
	assert_int(stats["requests_left_open"]).is_equal(1)
	assert_float(stats["request_wait"]).is_equal(6.0)


func test_a_level_is_told_done_once() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	(runner.find_child("StarMap") as StarMap).promote()
	Events.ending_chosen.emit(true)

	assert_array(_completed).has_size(1)


func _on_checkpoint(level: int, minute: int, stats: Dictionary[String, Variant]) -> void:
	_checkpoints.append([level, minute, stats])


func _on_completed(level: int, seconds: float, stats: Dictionary[String, Variant]) -> void:
	_completed.append([level, seconds, stats])
