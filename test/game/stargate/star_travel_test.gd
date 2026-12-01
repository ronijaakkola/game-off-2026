extends GdUnitTestSuite
## Travel between stars: with the stargate built and the star chart open, the pointer on
## a star one link away opens its card, and its Jump button takes the bus there. The chart
## closes into that star's system, and the bus flies in to dock beside its stargate
## burning no fuel, so an almost empty tank still gets there. Docking there is no quick
## stop, and the drive comes in cold even with the Warm drive. The capsules adrift in the
## system the bus left go with it, and a shield that was up drops as the chart opens. Esc
## closes the chart, staying in the same system, and leaves the pause menu shut, as does the
## Back button on the card of the star the bus is beside.

const SOL := "res://test/previews/sol_preview.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")

var _window_size: Vector2i


func before() -> void:
	SaveGame.use_test_files("star_travel")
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


func test_jumping_to_lyra_docks_beside_its_stargate_without_burning_fuel_or_a_quick_stop() -> void:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var star_map := runner.find_child("StarMap") as StarMap
	star_map.restore({"reached": 3}, runner.find_child("Mars") as Planet)
	(runner.find_child("BossPickUp") as BossPickUp).load_save({"stage": BossPickUp.Stage.BUILT})
	var bus := runner.find_child("Bus") as FrameshiftBus
	var tank := bus.get_fuel_tank()
	tank.fuel = 0.5 * tank.burn_per_unit
	bus.get_stats().get_traits().add(BusTraits.Type.WARM_DRIVE)
	bus.get_stats().get_traits().add(BusTraits.Type.HEAT_SHIELD)
	var shield := runner.find_child("BusShield") as BusShield
	shield.raise()
	assert_bool(shield.is_up()).is_true()
	var capsules := runner.find_child("CapsuleField") as CapsuleField
	var left_behind := capsules.place(bus.global_position + Vector3(6.0, 0.0, 0.0), 50)
	var chart := runner.find_child("StarChart") as StarChart
	var travel := runner.find_child("StarTravel") as StarTravel
	await travel.open()
	var over_chart := "The shield is up over the chart"
	assert_bool(shield.is_up()).override_failure_message(over_chart).is_false()
	var lyra := runner.find_child("Lyra") as StarSystem
	var camera := runner.scene().get_viewport().get_camera_3d()

	_send_motion(camera.unproject_position(lyra.global_position))
	var card := runner.find_child("StarCard") as StarCard
	var shown := await PauseProofWait.for_condition(card.is_shown, 2000)
	assert_bool(shown).override_failure_message("Lyra's card never showed").is_true()
	if is_failure():
		return
	await runner.simulate_frames(30)
	_send_click((card.find_child("JumpButton") as Button).get_global_rect().get_center())
	var closed := await PauseProofWait.for_signal(chart.closed, 8000)
	assert_bool(closed).override_failure_message("The chart never closed").is_true()
	if is_failure():
		return
	var parking := func() -> bool: return bus.state == FrameshiftBus.State.PARKING
	assert_bool(await PauseProofWait.for_condition(parking, 8000)).is_true()
	# The next course, set as it parks, keeps the stop no quick one.
	var gate_planet := Stargate.find(get_tree(), lyra).planet
	var other := lyra.get_planets().filter(func(p: Planet) -> bool: return p != gate_planet)
	bus.plot_course(RouteStop.at_planet(other[0] as Planet))
	var docked := func() -> bool: return bus.state == FrameshiftBus.State.DOCKED
	assert_bool(await PauseProofWait.for_condition(docked, 8000)).is_true()

	assert_object(star_map.get_current()).is_same(lyra)
	var adrift := is_instance_valid(left_behind)
	assert_bool(adrift).override_failure_message("Sol's capsule is still adrift").is_false()
	assert_object(bus.get_docked_planet()).is_same(Stargate.find(get_tree(), lyra).planet)
	assert_float(tank.fuel).is_equal(0.5 * tank.burn_per_unit)
	assert_bool(bus.drive.is_quick_stop()).is_false()
	assert_float(bus.get_warmth()).is_equal(0.0)


func test_esc_closes_the_chart_and_not_into_the_pause_menu() -> void:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var star_map := runner.find_child("StarMap") as StarMap
	star_map.restore({"reached": 3}, runner.find_child("Mars") as Planet)
	(runner.find_child("BossPickUp") as BossPickUp).load_save({"stage": BossPickUp.Stage.BUILT})
	var chart := runner.find_child("StarChart") as StarChart
	var sol := star_map.get_current()
	await (runner.find_child("StarTravel") as StarTravel).open()

	var event := InputEventAction.new()
	event.action = &"pause"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var closed := await PauseProofWait.for_signal(chart.closed, 8000)

	assert_bool(closed).override_failure_message("The chart never closed").is_true()
	assert_bool((runner.find_child("PauseMenu") as PauseMenu).visible).is_false()
	assert_object(star_map.get_current()).is_same(sol)


func test_the_card_of_the_star_the_bus_is_beside_goes_back_to_it() -> void:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var star_map := runner.find_child("StarMap") as StarMap
	star_map.restore({"reached": 3}, runner.find_child("Mars") as Planet)
	(runner.find_child("BossPickUp") as BossPickUp).load_save({"stage": BossPickUp.Stage.BUILT})
	var chart := runner.find_child("StarChart") as StarChart
	var sol := star_map.get_current()
	await (runner.find_child("StarTravel") as StarTravel).open()
	var camera := runner.scene().get_viewport().get_camera_3d()

	_send_motion(camera.unproject_position(sol.global_position))
	var card := runner.find_child("StarCard") as StarCard
	var shown := await PauseProofWait.for_condition(card.is_shown, 2000)
	assert_bool(shown).override_failure_message("Sol's card never showed").is_true()
	if is_failure():
		return
	await runner.simulate_frames(30)
	var button := card.find_child("JumpButton") as Button
	assert_str(button.text).is_equal("Back to %s" % sol.display_name)
	_send_click(button.get_global_rect().get_center())
	var closed := await PauseProofWait.for_signal(chart.closed, 8000)

	assert_bool(closed).override_failure_message("The chart never closed").is_true()
	assert_object(star_map.get_current()).is_same(sol)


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
