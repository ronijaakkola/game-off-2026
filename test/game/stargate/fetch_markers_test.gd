extends GdUnitTestSuite
## The things The Boss has the player fetch: a marker over each one's planet until the bus
## docks there, and the planet's own pick-up marker for anyone waiting there first.

const SOL := "res://test/previews/sol_preview.tscn"


func test_each_thing_has_a_marker_over_its_planet_until_it_is_fetched() -> void:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var pick_up := runner.find_child("BossPickUp") as BossPickUp
	var markers := runner.find_child("PickUpMarkers") as PickUpMarkers
	var mars := runner.find_child("Mars") as Planet
	var saturn := runner.find_child("Saturn") as Planet
	pick_up.briefcase_planet = mars
	pick_up.bowtie_planet = saturn

	pick_up.load_save({"stage": BossPickUp.Stage.BUILT})
	await runner.simulate_frames(2)

	assert_bool(markers.has_marker(mars)).is_true()
	assert_bool(markers.has_marker(saturn)).is_true()

	(runner.find_child("Goals") as GoalTracker).get_goals()[0].bus_docked(mars)
	await runner.simulate_frames(2)

	assert_bool(markers.has_marker(mars)).is_false()
	assert_bool(markers.has_marker(saturn)).is_true()


func test_someone_waiting_at_the_planet_keeps_it_until_they_are_gone() -> void:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var pick_up := runner.find_child("BossPickUp") as BossPickUp
	var markers := runner.find_child("PickUpMarkers") as PickUpMarkers
	var mars := runner.find_child("Mars") as Planet
	pick_up.briefcase_planet = mars
	var vip := Passenger.new(BossPassenger.TYPE, null, 60.0, 0.0)
	markers.show_marker(mars, vip, "Waiting for a pick-up")
	var theirs := markers.get_marker(mars)

	pick_up.load_save({"stage": BossPickUp.Stage.BUILT})
	await runner.simulate_frames(2)

	assert_object(markers.get_marker(mars)).is_same(theirs)

	markers.remove_marker(mars)
	await runner.simulate_frames(2)

	assert_bool(markers.has_marker(mars)).is_true()
	assert_object(markers.get_marker(mars)).is_not_same(theirs)
