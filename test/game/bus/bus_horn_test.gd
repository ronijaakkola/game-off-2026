extends GdUnitTestSuite
## The bus's horn in the solar system: the Honk key shows once the bus has a horn, and a
## honk near a planet, the one the bus is docked at too, can bring someone new to its line,
## once, which the quick text over the bus says.

const SCENE := "res://game/solar_system/solar_system.tscn"
## The most frames the bus gets to fly from Ember to within a honk of Terra.
const FLIGHT_FRAMES := 3000

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func test_the_key_shows_only_once_the_bus_has_a_horn() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var key := runner.find_child("HonkKey") as BusKey
	assert_bool(key.visible).is_false()

	_fit_horn(runner)
	await runner.simulate_frames(2)

	assert_bool(key.visible).is_true()


func test_the_key_honks_and_a_planet_nearby_answers_once() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var horn := _fit_horn(runner)
	var waiting := runner.find_child("WaitingPassengers") as WaitingPassengers
	var terra := runner.find_child("Terra") as Planet
	await _fly_near(runner, terra)
	_empty(waiting, terra)

	var key := runner.find_child("HonkKey") as BusKey
	runner.set_mouse_position(key.get_global_rect().get_center())
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()
	runner.simulate_mouse_button_release(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()

	assert_int(waiting.count_at(terra)).is_equal(1)

	# It has heard a honk, so the next one brings nobody.
	horn.honk()

	assert_int(waiting.count_at(terra)).is_equal(1)


func test_a_honk_brings_someone_where_the_bus_waits_but_not_without_a_horn() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var waiting := runner.find_child("WaitingPassengers") as WaitingPassengers
	var horn := runner.find_child("BusHorn") as BusHorn
	var quick := runner.find_child("BusQuickText") as BusQuickText
	horn.chance = 1.0
	var total := waiting.count_all()

	# No horn yet: nothing sounds and nobody comes.
	horn.honk()

	assert_int(waiting.count_all()).is_equal(total)
	assert_bool(quick.visible).is_false()

	_fit_horn(runner)
	var home := bus.get_docked_planet()
	_empty(waiting, home)
	horn.honk()

	assert_int(waiting.count_at(home)).is_equal(1)
	assert_bool(quick.visible).is_true()


func test_a_honk_that_brings_nobody_says_nothing() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var horn := _fit_horn(runner)
	var quick := runner.find_child("BusQuickText") as BusQuickText
	horn.chance = 0.0

	horn.honk()

	assert_bool(quick.visible).is_false()


# Gives the bus its horn, and makes every planet that hears a honk answer.
# Its key fades out with the HUD but still hears R, so the horn itself refuses.
func test_the_honk_key_does_not_sound_with_the_star_chart_open() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var horn := _fit_horn(runner)
	await runner.simulate_frames(2)
	(runner.find_child("StarChart") as StarChart).open()
	monitor_signals(horn)

	runner.simulate_action_press(&"honk")
	await runner.await_input_processed()
	runner.simulate_action_release(&"honk")
	await runner.await_input_processed()

	await assert_signal(horn).wait_until(200).is_not_emitted("honked")
	assert_bool(horn.is_ready()).is_false()


func _fit_horn(runner: GdUnitSceneRunner) -> BusHorn:
	var bus := runner.find_child("Bus") as FrameshiftBus
	bus.get_stats().get_traits().add(BusTraits.Type.HONK)
	var horn := runner.find_child("BusHorn") as BusHorn
	horn.chance = 1.0
	return horn


# Flies the bus from where it is docked until [param planet] is well within a honk.
func _fly_near(runner: GdUnitSceneRunner, planet: Planet) -> void:
	var bus := runner.find_child("Bus") as FrameshiftBus
	bus.charge_time = 0.0
	bus.plot_course(RouteStop.at_planet(planet))
	bus.frameshift_held = true
	for i: int in FLIGHT_FRAMES / 10:
		await runner.simulate_frames(10)
		if (
			bus.global_position.distance_to(planet.get_body_global_position())
			< BusHorn.REACH * 0.75
		):
			bus.frameshift_held = false
			return
	fail("The bus never got near %s" % planet.name)


# Takes everyone waiting at [param planet] out of its line.
func _empty(waiting: WaitingPassengers, planet: Planet) -> void:
	for passenger: Passenger in waiting.get_waiting(planet):
		waiting.take(planet, passenger)
