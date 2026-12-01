extends GdUnitTestSuite
## The star chart: opening pulls the camera back until the planets are gone and the bus sits
## beside its star, and closing puts the map back as it was.

const SCENE := "res://game/solar_system/solar_system.tscn"


func test_opening_leaves_the_stars_with_the_bus_beside_its_own() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var rig := runner.find_child("CameraRig") as CameraRig
	var bus := runner.find_child("Bus") as FrameshiftBus
	var planet := bus.get_docked_planet()
	var star_map := runner.find_child("StarMap") as StarMap
	var star := star_map.get_nearest_system(bus.global_position).global_position

	chart.open()
	await await_signal_on(chart, "opened", [], 4000)

	assert_bool(chart.is_open()).is_true()
	assert_bool(rig.locked).is_true()
	assert_float(rig.distance).is_equal_approx(chart.chart_distance, 0.01)
	assert_float(planet.body_scale).is_less(0.01)
	var sky := runner.find_child("SpaceSky") as SpaceSky
	assert_bool(sky.background_color.is_equal_approx(chart.background_color)).is_true()
	assert_float(chart.get_orbit_share()).is_equal(0.0)
	var model := bus.get_model()
	var beside := model.global_position.distance_to(star)
	assert_float(beside).is_equal_approx(chart.bus_star_distance, 0.01)
	# The bus's own animation leaves the model where the chart put it.
	await runner.simulate_frames(30)
	assert_float(model.global_position.distance_to(star)).is_equal_approx(beside, 0.01)
	# The HUD stays, without the planet's dock panel.
	assert_bool((runner.find_child("GoalPanel") as Control).visible).is_true()
	assert_bool((runner.find_child("PassengerPanel") as Control).visible).is_true()
	assert_object((runner.find_child("DockPanel") as DockPanel).planet).is_null()


func test_closing_puts_the_map_back() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var rig := runner.find_child("CameraRig") as CameraRig
	var sky := runner.find_child("SpaceSky") as SpaceSky
	var bus := runner.find_child("Bus") as FrameshiftBus
	var planet := bus.get_docked_planet()
	var place := rig.position
	var distance := rig.distance
	var color := sky.background_color
	chart.open()
	await await_signal_on(chart, "opened", [], 4000)

	chart.close()
	await await_signal_on(chart, "closed", [], 4000)
	await runner.simulate_frames(3)

	assert_bool(chart.is_open()).is_false()
	assert_bool(rig.locked).is_false()
	assert_vector(rig.position).is_equal_approx(place, Vector3.ONE * 0.01)
	assert_float(rig.distance).is_equal_approx(distance, 0.01)
	assert_bool(sky.background_color.is_equal_approx(color)).is_true()
	assert_float(planet.body_scale).is_equal(1.0)
	assert_float(chart.get_orbit_share()).is_equal(1.0)
	var model := bus.get_model()
	assert_float(model.global_position.distance_to(bus.global_position)).is_less(3.0)
	assert_vector(model.scale).is_equal(Vector3.ONE)
	assert_object((runner.find_child("DockPanel") as DockPanel).planet).is_same(planet)


func test_opening_closes_the_open_planet() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var system := runner.scene() as SolarSystem
	var bus := runner.find_child("Bus") as FrameshiftBus
	system.open_planet(bus.get_docked_planet())
	var chart := runner.find_child("StarChart") as StarChart

	chart.open()
	await await_signal_on(chart, "opened", [], 4000)

	assert_object(system.get_open_planet()).is_null()
	assert_bool((runner.find_child("CameraRig") as CameraRig).is_focused()).is_false()
	assert_bool((runner.find_child("PlanetPanel") as Control).visible).is_false()


func test_the_temperature_and_the_stars_hold_while_it_is_open() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var bus := runner.find_child("Bus") as FrameshiftBus
	var system := (runner.find_child("StarMap") as StarMap).get_current()
	# Left in the hot zone, where it heats standing still too.
	var heat := bus.temperature
	bus.global_position = system.global_position + Vector3.RIGHT * (heat.star_radius + 1.0)
	chart.open()
	await await_signal_on(chart, "opened", [], 4000)
	var degrees := heat.temperature

	await runner.simulate_frames(120)

	assert_float(heat.temperature).is_equal(degrees)
	assert_bool(system.held).is_true()

	chart.close()
	await await_signal_on(chart, "closed", [], 4000)
	assert_bool(system.held).is_false()
	await runner.simulate_frames(60)
	assert_float(heat.temperature).is_greater(degrees)


func test_the_bus_goes_round_its_star_to_under_it() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var bus := runner.find_child("Bus") as FrameshiftBus
	var system := (runner.find_child("StarMap") as StarMap).get_current()
	var star := system.global_position
	# Left across the star from the camera, so the straight way under it crosses the star.
	bus.process_mode = Node.PROCESS_MODE_DISABLED
	bus.global_position = star + Vector3(0.0, 0.0, -10.0)
	var model := bus.get_model()

	chart.open()
	var nearest := INF
	while not chart.is_still():
		await runner.simulate_frames(1)
		nearest = minf(nearest, model.global_position.distance_to(star))

	assert_float(nearest).is_greater(system.star_radius * 2.0)
	var camera := runner.scene().get_viewport().get_camera_3d()
	var on_screen := camera.unproject_position(model.global_position)
	var star_on_screen := camera.unproject_position(star)
	assert_float(on_screen.x).is_equal_approx(star_on_screen.x, 1.0)
	assert_float(on_screen.y).is_greater(star_on_screen.y)


func test_a_star_in_view_as_the_chart_opens_comes_in_from_past_the_edge() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var star_map := runner.find_child("StarMap") as StarMap
	var rig := runner.find_child("CameraRig") as CameraRig
	var lyra := runner.find_child("Lyra") as StarSystem
	star_map.restore({"reached": 3}, runner.find_child("Earth") as Planet)
	# Zoomed out over Sol on Lyra's side, so Lyra's place is in view.
	rig.move_to(star_map.get_current().position + Vector3(-15.0, 0.0, 0.0))
	rig.set_distance(rig.max_distance)
	await runner.simulate_frames(3)
	var camera := runner.scene().get_viewport().get_camera_3d()
	assert_bool(camera.is_position_in_frustum(lyra.global_position)).is_true()

	chart.open()
	await runner.simulate_frames(2)

	assert_bool(camera.is_position_in_frustum(lyra.star.global_position)).is_false()
	await await_signal_on(chart, "opened", [], 4000)
	assert_vector(lyra.star.position).is_equal(Vector3.ZERO)


func test_the_bus_flies_to_another_star_clear_of_both() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var chart := runner.find_child("StarChart") as StarChart
	var star_map := runner.find_child("StarMap") as StarMap
	var bus := runner.find_child("Bus") as FrameshiftBus
	var lyra := runner.find_child("Lyra") as StarSystem
	star_map.restore({"reached": 3}, runner.find_child("Earth") as Planet)
	var sol := star_map.get_current()
	bus.process_mode = Node.PROCESS_MODE_DISABLED
	# Across each star from the other, so the straight way between the two crosses both.
	var along := (lyra.position - sol.position).normalized()
	bus.global_position = sol.position - along * 8.0
	chart.open()
	await await_signal_on(chart, "opened", [], 4000)
	var model := bus.get_model()
	var enter := func() -> void:
		star_map.enter(lyra)
		bus.global_position = lyra.position + along * 8.0

	chart.travel(enter)
	var nearest := INF
	while chart.is_travelling():
		await runner.simulate_frames(1)
		for star: StarSystem in [sol, lyra]:
			var gap := model.global_position.distance_to(star.position) / star.star_radius
			nearest = minf(nearest, gap)

	assert_float(nearest).is_greater(1.6)
	var beside := model.global_position.distance_to(lyra.position)
	assert_float(beside).is_equal_approx(chart.bus_star_distance, 0.01)
