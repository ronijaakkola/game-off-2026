extends GdUnitTestSuite
## What the analytics make of the bus events. Sending needs a web build (docs/online.md).

const Tracking := preload("res://core/online/tracking.gd")


func test_play_time_sorts_into_minute_buckets() -> void:
	assert_str(Tracking.minutes_bucket(0.0)).is_equal("0-5")
	assert_str(Tracking.minutes_bucket(299.0)).is_equal("0-5")
	assert_str(Tracking.minutes_bucket(300.0)).is_equal("5-10")
	assert_str(Tracking.minutes_bucket(25.0 * 60.0)).is_equal("20-30")
	assert_str(Tracking.minutes_bucket(2.0 * 3600.0)).is_equal("60+")


func test_every_bus_event_is_safe_to_track_offline() -> void:
	var stats: Dictionary[String, Variant] = {"deliveries": 3}
	Events.level_started.emit(1, "new")
	Events.level_checkpoint_reached.emit(1, 2, stats)
	Events.level_completed.emit(1, 400.0, stats)
	Events.upgrade_researched.emit("Door chime", 1, 3, 1)
	Events.tutorial_started.emit()
	Events.tutorial_finished.emit(true)
	Events.ending_chosen.emit(true)
	assert_bool(Online.is_enabled()).is_false()
