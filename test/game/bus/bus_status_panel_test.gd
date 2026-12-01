extends GdUnitTestSuite
## The bus status panel in the solar system: it says what the bus is doing and how much
## fuel is left, and holding its Frameshift key charges the drive, but not while the bus
## cools down after overheating. Near a black hole its readouts scramble.

const SCENE := "res://game/solar_system/solar_system.tscn"

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func test_holding_the_key_charges_and_letting_go_drains_and_keeps_the_course() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var terra := runner.find_child("Terra") as Planet
	var key := runner.find_child("FrameshiftKey") as FrameshiftKey
	assert_bool(key.disabled).is_true()
	bus.plot_course(RouteStop.at_planet(terra))
	await runner.simulate_frames(2)
	assert_int(bus.state).is_equal(FrameshiftBus.State.DOCKED)
	assert_str(_text(runner, "StateLabel")).is_equal("Hold Frameshift to leave")
	assert_bool(key.disabled).is_false()
	assert_float(key.charge).is_equal(0.0)

	runner.set_mouse_position(key.get_global_rect().get_center())
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	await runner.simulate_frames(5)

	assert_int(bus.state).is_equal(FrameshiftBus.State.CHARGING)
	assert_str(_text(runner, "StateLabel")).is_equal("Charging frameshift")
	assert_float(key.charge).is_greater(0.0)

	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	await assert_func(bus, "get_charge_progress").wait_until(2000).is_equal(0.0)
	await runner.simulate_frames(1)

	assert_int(bus.state).is_equal(FrameshiftBus.State.DOCKED)
	assert_float(key.charge).is_equal(0.0)
	assert_array(bus.get_route_planets()).contains_exactly([terra])
	assert_bool(key.disabled).is_false()


# Space used to work the key only once a click had given it focus.
func test_space_charges_without_clicking_the_key_first() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	bus.plot_course(RouteStop.at_planet(runner.find_child("Terra") as Planet))
	await runner.simulate_frames(2)

	runner.simulate_key_press(KEY_SPACE)
	await runner.await_input_processed()
	await runner.simulate_frames(5)

	assert_int(bus.state).is_equal(FrameshiftBus.State.CHARGING)
	assert_float((runner.find_child("FrameshiftKey") as FrameshiftKey).charge).is_greater(0.0)

	runner.simulate_key_release(KEY_SPACE)
	await runner.await_input_processed()
	assert_bool(bus.frameshift_held).is_false()


func test_pressing_the_key_without_a_route_hints_to_set_one_once() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var key := runner.find_child("FrameshiftKey") as FrameshiftKey
	assert_bool(key.disabled).is_true()

	runner.set_mouse_position(key.get_global_rect().get_center())
	runner.simulate_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	runner.simulate_key_pressed(KEY_SPACE)
	await runner.await_input_processed()

	assert_int(_no_route_hints(runner).size()).is_equal(1)


func test_pressing_the_key_while_cooling_down_brings_no_route_hint() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	bus.plot_course(RouteStop.at_planet(runner.find_child("Terra") as Planet))
	bus.temperature.set_temperature(bus.temperature.overheat_temperature)
	await runner.simulate_frames(2)
	assert_bool(bus.temperature.is_cooling()).is_true()

	runner.simulate_key_pressed(KEY_SPACE)
	await runner.await_input_processed()

	assert_array(_no_route_hints(runner)).is_empty()


func test_the_key_pops_up_once_charged_and_its_release_doesnt_stop_the_bus() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	bus.charge_time = 0.2
	bus.plot_course(RouteStop.at_planet(runner.find_child("Terra") as Planet))
	await runner.simulate_frames(2)
	var key := runner.find_child("FrameshiftKey") as FrameshiftKey
	runner.set_mouse_position(key.get_global_rect().get_center())
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()

	await assert_func(bus, "is_at_planet").wait_until(2000).is_false()
	await runner.simulate_frames(1)

	assert_bool(key.stop).is_true()
	assert_bool(key.is_pressed()).is_false()
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	await runner.simulate_frames(1)
	assert_bool(bus.is_stopping()).is_false()
	assert_array(bus.get_route_planets()).has_size(1)


func test_shows_the_fuel_left_and_says_when_it_runs_out_at_a_planet() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var tank := (runner.find_child("Bus") as FrameshiftBus).get_fuel_tank()
	assert_str(_text(runner, "FuelAmount")).is_equal("100%")
	tank.fuel = tank.capacity * 0.4
	await runner.simulate_frames(1)
	assert_str(_text(runner, "FuelAmount")).is_equal("40%")

	tank.drain()
	await runner.simulate_frames(1)

	assert_str(_text(runner, "FuelAmount")).is_equal("0%")
	assert_str(_text(runner, "StateLabel")).is_equal("Out of fuel: refuel here")


func test_near_a_black_hole_the_readouts_scramble_but_the_fuel_and_heat_are_untouched() -> void:
	var reduce_motion := Settings.reduce_motion
	# Under Reduce motion the scramble holds still on ERR, so it can be read.
	Settings.reduce_motion = true
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var system := (runner.find_child("StarMap") as StarMap).get_current()
	system.scrambles_gauges = true
	var heat := bus.temperature
	var degrees := heat.temperature
	bus.global_position = system.global_position + Vector3.RIGHT * (heat.star_radius + 1.0)
	await runner.simulate_frames(3)

	assert_str(_text(runner, "FuelAmount")).is_equal("ERR")
	assert_str(_text(runner, "TemperatureAmount")).is_equal("ERR")
	assert_float(bus.get_fuel_tank().get_fraction()).is_equal(1.0)
	assert_float(heat.temperature).is_equal(degrees)

	system.scrambles_gauges = false
	await runner.simulate_frames(1)
	assert_str(_text(runner, "FuelAmount")).is_equal("100%")
	Settings.reduce_motion = reduce_motion


func test_overheated_a_course_can_be_set_but_the_key_is_off_until_it_cools_down() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var terra := runner.find_child("Terra") as Planet
	var key := runner.find_child("FrameshiftKey") as FrameshiftKey
	bus.temperature.cooldown_time = 0.3
	bus.temperature.set_temperature(bus.temperature.overheat_temperature)
	bus.plot_course(RouteStop.at_planet(terra))
	bus.frameshift_held = true
	await runner.simulate_frames(2)

	assert_array(bus.get_route_planets()).contains([terra])
	assert_int(bus.state).is_equal(FrameshiftBus.State.DOCKED)
	assert_str(_text(runner, "StateLabel")).is_equal("Overheated, cooling down")
	assert_bool(key.disabled).is_true()

	await assert_func(bus.temperature, "is_cooling").wait_until(2000).is_false()
	await runner.simulate_frames(2)
	assert_bool(key.disabled).is_false()
	assert_int(bus.state).is_equal(FrameshiftBus.State.CHARGING)


func test_the_temperature_label_shortens_beside_both_small_keys_so_the_gauges_match() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var traits := (runner.find_child("Bus") as FrameshiftBus).get_stats().get_traits()
	var fuel := runner.find_child("FuelGauge") as Control
	var temperature := runner.find_child("TemperatureBox") as Control
	assert_str(_text(runner, "TemperatureLabel")).is_equal("Temperature")

	traits.add(BusTraits.Type.HEAT_SHIELD)
	await runner.simulate_frames(2)
	assert_str(_text(runner, "TemperatureLabel")).is_equal("Temperature")
	assert_float(temperature.size.x).is_equal(fuel.size.x)

	traits.add(BusTraits.Type.HONK)
	await runner.simulate_frames(2)
	assert_str(_text(runner, "TemperatureLabel")).is_equal("Temp")
	assert_float(temperature.size.x).is_equal(fuel.size.x)


func test_the_shield_key_raises_the_shield_and_latches_and_again_lowers_it() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var shield := runner.find_child("BusShield") as BusShield
	var key := runner.find_child("ShieldKey") as ShieldKey
	assert_bool(key.visible).is_false()
	bus.get_stats().get_traits().add(BusTraits.Type.HEAT_SHIELD)
	await runner.simulate_frames(2)
	assert_bool(key.visible).is_true()
	assert_bool(key.up).is_false()
	assert_bool(key.disabled).is_false()

	await _click(runner, key)
	assert_bool(shield.is_up()).is_true()
	assert_bool(key.up).is_true()
	# It stays on, so a second press can lower the shield.
	assert_bool(key.disabled).is_false()

	await _click(runner, key)
	assert_bool(shield.is_up()).is_false()
	assert_bool(key.up).is_false()


func test_e_works_the_shield_key_and_r_the_honk_key_once_the_bus_has_them() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var shield := runner.find_child("BusShield") as BusShield
	var horn := runner.find_child("BusHorn") as BusHorn
	var waiting := runner.find_child("WaitingPassengers") as WaitingPassengers
	horn.chance = 1.0
	waiting.max_total = waiting.count_all() + 3

	# Without the keys showing, the letters do nothing.
	await _tap(runner, KEY_E)
	await _tap(runner, KEY_R)
	assert_bool(shield.is_up()).is_false()

	bus.get_stats().get_traits().add(BusTraits.Type.HEAT_SHIELD)
	bus.get_stats().get_traits().add(BusTraits.Type.HONK)
	await runner.simulate_frames(2)
	await _tap(runner, KEY_E)
	assert_bool(shield.is_up()).is_true()
	await _tap(runner, KEY_E)
	assert_bool(shield.is_up()).is_false()

	# Held, R keeps the Honk cap down as the pointer does, and let go it comes back up.
	var honk_key := runner.find_child("HonkKey") as BusKey
	var before := waiting.count_all()
	runner.simulate_key_press(KEY_R)
	await runner.await_input_processed()
	assert_int(waiting.count_all()).is_greater(before)
	assert_bool(honk_key._is_down()).is_true()
	runner.simulate_key_release(KEY_R)
	await runner.await_input_processed()
	assert_bool(honk_key._is_down()).is_false()


func _tap(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_press(key)
	await runner.await_input_processed()
	runner.simulate_key_release(key)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _click(runner: GdUnitSceneRunner, key: Control) -> void:
	runner.set_mouse_position(key.get_global_rect().get_center())
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _text(runner: GdUnitSceneRunner, label: String) -> String:
	return (runner.find_child(label) as Label).text


func test_the_preview_shows_the_bus_travelling_with_three_of_eight_seats_taken() -> void:
	var runner := scene_runner("res://test/previews/bus_status_panel_preview.tscn")
	await runner.simulate_frames(10)
	assert_str(_text(runner, "StateLabel")).is_equal("Travelling to Terra")
	assert_str(_text(runner, "SeatLabel")).is_equal("3/8")
	var key := runner.find_child("FrameshiftKey") as FrameshiftKey
	assert_bool(key.disabled).is_false()
	assert_bool(key.stop).is_true()


func _no_route_hints(runner: GdUnitSceneRunner) -> Array[Notice]:
	var notices := (runner.find_child("Notices") as NoticeStack).get_notices()
	return notices.filter(
		func(notice: Notice) -> bool: return notice.get_text() == BusStatusPanel.NO_ROUTE
	)
