extends GdUnitTestSuite
## The trip to the company headquarters: once The Boss's briefcase and bowtie are fetched
## their transmission opens by itself, with them holding the one and wearing the other, and
## answered, gives the goal to go there. The next
## time the star chart opens the headquarters' star shows on it, a jump away from the
## first star, and the jump docks the bus at its one planet, which meets the goal.

const VELA := "res://test/previews/solar_system_preview.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")

var _window_size: Vector2i


func before() -> void:
	SaveGame.use_test_files("headquarters_trip")
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)


func after() -> void:
	SaveGame.use_player_files()
	get_tree().root.size = _window_size


func after_test() -> void:
	get_tree().paused = false


func test_fetching_everything_leads_to_a_jump_that_docks_at_the_headquarters() -> void:
	var runner := scene_runner(VELA)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var star_map := runner.find_child("StarMap") as StarMap
	var bus := runner.find_child("Bus") as FrameshiftBus
	star_map.restore({"reached": 3}, bus.get_docked_planet())
	var done := {"state": Goal.State.COMPLETED}
	var pick_up := runner.find_child("BossPickUp") as BossPickUp
	pick_up.load_save({"stage": BossPickUp.Stage.BUILT, "goals": [done, done]})
	var trip := runner.find_child("HeadquartersTrip") as HeadquartersTrip
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel

	assert_bool(star_map.is_headquarters_shown()).is_false()
	var called := await PauseProofWait.for_condition(panel.is_open, 8000)
	assert_bool(called).override_failure_message("The Boss never called").is_true()
	if is_failure():
		return
	for kind: String in [PortraitProps.TIE, PortraitProps.BRIEFCASE]:
		var parts := panel.find_children("*" + kind, "Node3D", true, false)
		var shown := (
			not parts.is_empty() and parts.all(func(part: Node3D) -> bool: return part.visible)
		)
		(
			assert_bool(shown)
			. override_failure_message("The Boss calls without their " + kind)
			. is_true()
		)
	panel.skip()
	panel.accept()
	assert_bool(await PauseProofWait.for_condition(trip.is_due, 4000)).is_true()
	var goals := (runner.find_child("Goals") as GoalTracker).get_goals()
	assert_int(goals.size()).is_equal(3)

	var travel := runner.find_child("StarTravel") as StarTravel
	var chart := runner.find_child("StarChart") as StarChart
	travel.open()
	var picking := func() -> bool: return travel._picking
	assert_bool(await PauseProofWait.for_condition(picking, 12000)).is_true()
	var headquarters := star_map.headquarters
	assert_bool(star_map.is_headquarters_shown()).is_true()
	assert_bool(star_map.can_travel(headquarters)).is_true()
	assert_bool(star_map.can_travel(runner.find_child("Sol") as StarSystem)).is_false()
	assert_vector(headquarters.star.scale).is_equal_approx(Vector3.ONE, Vector3.ONE * 0.01)

	# The chart has slid over toward the new star, and pans sideways from there, no
	# further than the end stars.
	var rig := runner.find_child("CameraRig") as CameraRig
	var slid := rig.position
	assert_float(slid.x).is_less(0.0)
	Input.action_press(&"camera_pan_left")
	await runner.simulate_frames(240)
	Input.action_release(&"camera_pan_left")
	await runner.simulate_frames(30)
	assert_float(rig.position.x).is_less(slid.x)
	assert_float(rig.position.x).is_greater_equal(headquarters.position.x - 0.5)
	assert_bool(rig.locked).is_false()
	var camera := runner.scene().get_viewport().get_camera_3d()
	_send_motion(camera.unproject_position(headquarters.global_position))
	var card := runner.find_child("StarCard") as StarCard
	var shown := await PauseProofWait.for_condition(card.is_shown, 2000)
	assert_bool(shown).override_failure_message("The headquarters' card never showed").is_true()
	if is_failure():
		return
	assert_str((card.find_child("NameLabel") as Label).text).is_equal("Horizon")
	assert_str((card.find_child("PlanetsLabel") as Label).text).is_equal("1 planet")
	await runner.simulate_frames(30)
	_send_click((card.find_child("JumpButton") as Button).get_global_rect().get_center())
	assert_bool(await PauseProofWait.for_signal(chart.closed, 8000)).is_true()
	assert_bool(await PauseProofWait.for_condition(bus.is_at_planet, 12000)).is_true()

	assert_object(star_map.get_current()).is_same(headquarters)
	assert_object(bus.get_docked_planet()).is_same(headquarters.home)
	# Its planet has only just left the top of its orbit, 12 o'clock on screen.
	var out := headquarters.home.get_body_global_position() - headquarters.global_position
	var view := runner.scene().get_viewport().get_camera_3d().global_basis
	assert_float(out.dot(-RouteStop.flat(view.z).normalized())).is_greater(10.0)
	assert_float(absf(out.dot(RouteStop.flat(view.x).normalized()))).is_less(4.0)
	assert_bool(goals[2].is_met()).is_true()
	assert_bool(headquarters.visible).is_true()
	assert_bool(rig.sideways_only).is_false()
	assert_vector(rig.position).is_equal_approx(headquarters.position, Vector3.ONE * 0.1)

	# A run continued from there is there.
	assert_int(int(trip.to_save()["stage"])).is_equal(HeadquartersTrip.Stage.ARRIVED)
	star_map.restore({"reached": 3}, headquarters.home)
	assert_object(star_map.get_current()).is_same(headquarters)
	assert_bool(star_map.is_headquarters_shown()).is_true()


# Through Input alone, at the window's base size, where its pixels are the viewport's.
func _send_motion(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# A press and its release, which a Button needs to count as pressed.
func _send_click(at: Vector2) -> void:
	_send_motion(at)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
