extends GdUnitTestSuite
## Finding the HQ: docked at the headquarters' planet, The Boss calls by themselves and
## marks a spot beside the black hole. The hole stops the bus short of it; in the spot the
## bus stops for good, and the CEO's call opens by itself and closes after its three parts.

const HORIZON := "res://test/previews/horizon_preview.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")


func before() -> void:
	SaveGame.use_test_files("headquarters_search")


func after() -> void:
	SaveGame.use_player_files()


func after_test() -> void:
	get_tree().paused = false


func test_the_spot_by_the_hole_stops_the_bus_and_the_ceo_calls() -> void:
	var runner := scene_runner(HORIZON)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var done := {"state": Goal.State.COMPLETED}
	var pick_up := runner.find_child("BossPickUp") as BossPickUp
	pick_up.load_save({"stage": BossPickUp.Stage.BUILT, "goals": [done, done]})
	var trip := runner.find_child("HeadquartersTrip") as HeadquartersTrip
	trip.load_save({"stage": HeadquartersTrip.Stage.ARRIVED})
	var search := runner.find_child("HeadquartersSearch") as HeadquartersSearch
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel
	var bus := runner.find_child("Bus") as FrameshiftBus
	var hole := (runner.find_child("StarMap") as StarMap).headquarters

	# The Boss calls by themselves, with the bus held meanwhile.
	var called := await PauseProofWait.for_condition(panel.is_open, 8000)
	assert_bool(called).override_failure_message("The Boss never called").is_true()
	if is_failure():
		return
	assert_bool(bus.route_locked).is_true()
	panel.skip()
	panel.accept()
	var free := func() -> bool: return not bus.route_locked
	assert_bool(await PauseProofWait.for_condition(free, 4000)).is_true()
	var goals := (runner.find_child("Goals") as GoalTracker).get_goals()
	var find := goals.back() as SpotGoal
	assert_object(find).is_not_null()
	assert_int(int(search.to_save()["stage"])).is_equal(HeadquartersSearch.Stage.SEARCHING)

	# Straight at the hole, the bus stops short of touching it.
	bus.plot_course(RouteStop.at_point(hole.global_position))
	bus.frameshift_held = true
	var away := func() -> bool: return not bus.is_at_planet()
	assert_bool(await PauseProofWait.for_condition(away, 8000)).is_true()
	var stopped := func() -> bool: return bus.state == FrameshiftBus.State.HOLDING
	assert_bool(await PauseProofWait.for_condition(stopped, 20000)).is_true()
	var off := RouteStop.flat(bus.global_position - hole.global_position).length()
	assert_float(off).is_greater(hole.star_radius + FrameshiftBus.RADIUS)
	assert_bool(find.is_met()).is_false()

	# In the spot it stops for good, and the CEO's call opens by itself.
	# Round the hole first: the straight way to the spot from here would touch it.
	bus.plot_course(RouteStop.at_point(hole.global_position + Vector3(-6.0, 0.0, -3.0)))
	bus.plot_course(RouteStop.at_point(find.spot), true)
	bus.frameshift_held = true
	# With the bus's panel open, which hides the notices, the call still comes.
	var bus_panel := runner.find_child("BusPanel") as BusPanel
	bus_panel.open(bus)
	assert_bool(await PauseProofWait.for_condition(find.is_met, 20000)).is_true()
	assert_bool(bus.route_locked).is_true()
	assert_bool(bus.get_route_stops().is_empty()).is_true()
	var rang := await PauseProofWait.for_condition(panel.is_open, 20000)
	assert_bool(rang).override_failure_message("The CEO never called").is_true()
	if is_failure():
		return
	var closed := [false]
	search.call_closed.connect(func() -> void: closed[0] = true)
	for part: int in 3:
		assert_bool(closed[0]).is_false()
		panel.skip()
		panel.accept()
		await runner.simulate_frames(90)
	var over := func() -> bool: return closed[0]
	assert_bool(await PauseProofWait.for_condition(over, 4000)).is_true()
	assert_bool(bus.route_locked).is_true()
