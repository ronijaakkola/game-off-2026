extends GdUnitTestSuite
## The frameshift drive's charge, warmth and quick stop, stepped by hand, and as the bus
## drives it at a planet, frame by frame with a fixed step on still planets.

const BUS := "res://game/bus/bus.tscn"
const STEP := 0.05
# Long enough for any trip in these tests.
const MAX_STEPS := 2000
const CHARGE := 3.0
const QUICK := 7.0

var _drive: FrameshiftDrive
var _bus: FrameshiftBus
var _near: Planet
var _far: Planet


func before_test() -> void:
	_drive = FrameshiftDrive.new(CHARGE, QUICK)


func test_a_warm_charge_starts_from_the_warmth_left() -> void:
	# Docked 3.5 s of 7: half warm, so half a charge.
	_drive.begin_stop(true)
	_drive.wait(QUICK * 0.5)
	assert_float(_drive.get_warmth()).is_equal_approx(0.5, 0.001)
	assert_float(_drive.get_time_left()).is_equal_approx(CHARGE * 0.5, 0.001)
	_drive.held = true
	_drive.start()
	_advance(CHARGE * 0.5 - STEP)
	assert_bool(_drive.is_charged()).is_false()
	_advance(STEP * 2.0)
	assert_bool(_drive.is_charged()).is_true()
	assert_bool(_drive.is_quick_stop()).is_true()
	# Held the moment the stop's clock starts, it is charged at once.
	_drive.begin_stop(true)
	_drive.start()
	assert_bool(_drive.is_charged()).is_true()


func test_without_the_warm_drive_it_is_cold_and_no_quick_stop() -> void:
	_drive.begin_stop(false)
	assert_bool(_drive.is_warm()).is_false()
	assert_bool(_drive.is_quick_stop()).is_false()
	_drive.held = true
	_drive.start()
	_advance(CHARGE - STEP)
	assert_bool(_drive.is_charged()).is_false()
	_advance(STEP * 2.0)
	assert_bool(_drive.is_charged()).is_true()
	assert_bool(_drive.is_quick_stop()).is_false()


func test_letting_go_while_warm_drains_the_charge_as_the_warmth_runs_out() -> void:
	_drive.begin_stop(true)
	_drive.wait(QUICK * 0.5)
	_drive.held = true
	_drive.start()
	_advance(CHARGE * 0.25)

	_drive.held = false
	_advance(STEP)

	# Three quarters charged, it is warm with that much, and no charge is under way.
	assert_bool(_drive.is_drained()).is_true()
	assert_bool(_drive.is_warm()).is_true()
	assert_float(_drive.get_warmth()).is_equal_approx(0.75, 0.001)
	# It drains to empty as the warm time runs out: half of it, half the warmth.
	_drive.wait(QUICK * 0.25)
	assert_float(_drive.get_warmth()).is_equal_approx(0.375, 0.001)
	assert_bool(_drive.is_quick_stop()).is_true()
	_drive.wait(QUICK * 0.25)
	assert_float(_drive.get_warmth()).is_equal(0.0)
	assert_bool(_drive.is_warm()).is_false()
	assert_bool(_drive.is_quick_stop()).is_false()
	_drive.held = true
	_drive.start()
	assert_float(_drive.get_time_left()).is_equal(CHARGE)


func test_a_warm_charge_cleared_while_warm_keeps_what_it_charged_as_warmth() -> void:
	_drive.begin_stop(true)
	_drive.wait(QUICK * 0.5)
	_drive.held = true
	_drive.start()
	_advance(CHARGE * 0.25)

	_drive.clear()

	assert_bool(_drive.is_warm()).is_true()
	assert_float(_drive.get_warmth()).is_equal_approx(0.75, 0.001)
	assert_float(_drive.get_time_left()).is_equal_approx(CHARGE * 0.25, 0.001)


func test_with_no_warm_time_the_drive_holds_no_charge() -> void:
	_drive.quick_time = 0.0

	_drive.begin_stop(true)

	assert_bool(_drive.is_warm()).is_false()
	assert_float(_drive.get_warmth()).is_equal(0.0)
	assert_float(_drive.get_time_left()).is_equal(CHARGE)


func test_a_warm_charge_held_past_the_warm_time_is_still_a_quick_stop() -> void:
	_drive.begin_stop(true)
	_drive.wait(QUICK - STEP)
	_drive.held = true
	_drive.start()
	_advance(CHARGE * 0.5)
	_drive.wait(STEP * 2.0)
	assert_bool(_drive.is_warm()).is_false()
	assert_bool(_drive.is_quick_stop()).is_true()

	# Let go once cold, it drains as a cold charge does and is no quick stop.
	_drive.held = false
	_advance(STEP)

	assert_bool(_drive.is_drained()).is_false()
	assert_bool(_drive.is_quick_stop()).is_false()


func test_towed_in_or_ended_early_there_is_no_quick_stop() -> void:
	_drive.begin_stop(false)
	assert_bool(_drive.is_warm()).is_false()
	assert_bool(_drive.is_quick_stop()).is_false()

	_drive.begin_stop(true)
	_drive.end_stop()

	assert_bool(_drive.is_warm()).is_false()
	assert_float(_drive.get_warmth()).is_equal(0.0)
	assert_bool(_drive.is_quick_stop()).is_false()


func test_without_the_warm_drive_leaving_at_once_is_no_quick_stop() -> void:
	_bus_at_home()
	var quick := [0]
	_bus.left_quickly.connect(func() -> void: quick[0] += 1)
	_bus.plot_course(RouteStop.at_planet(_near))
	_bus.plot_course(RouteStop.at_planet(_far), true)
	assert_bool(_step_until_docked()).is_true()
	assert_object(_bus.get_docked_planet()).is_same(_near)
	assert_float(_bus.get_warmth()).is_equal(0.0)
	assert_bool(_bus.drive.is_quick_stop()).is_false()
	# Leaving let go of the key, so it waits for the player.
	_step_for(STEP)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.DOCKED)

	_bus.frameshift_held = true

	# A whole cold charge.
	_step_for(_bus.charge_time - 0.2)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.CHARGING)
	_step_for(0.4)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.FLYING)
	assert_int(quick[0]).is_equal(0)


func test_with_the_warm_drive_a_charge_from_warm_is_a_quick_stop() -> void:
	_bus_at_home()
	var quick := [0]
	_bus.left_quickly.connect(func() -> void: quick[0] += 1)
	_bus.get_stats().get_traits().add(BusTraits.Type.WARM_DRIVE)
	_bus.plot_course(RouteStop.at_planet(_near))
	_bus.plot_course(RouteStop.at_planet(_far), true)
	assert_bool(_step_until_docked()).is_true()
	assert_float(_bus.get_warmth()).is_greater(0.9)
	# Warm for as long as the quick stop lasts: held with a moment of it left, it still is one.
	_step_for(_bus.quick_time - 0.2)
	assert_float(_bus.get_warmth()).is_greater(0.0)

	_bus.frameshift_held = true

	# Nearly cold, it takes nearly a whole charge, and is still a quick stop past the warm time.
	_step_for(STEP)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.CHARGING)
	_step_for(_bus.charge_time * 0.8)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.CHARGING)
	assert_bool(_step_until(FrameshiftBus.State.FLYING)).is_true()
	assert_int(quick[0]).is_equal(1)


func test_letting_go_while_warm_keeps_the_charge_draining_until_the_drive_is_cold() -> void:
	_bus_at_home()
	var quick := [0]
	_bus.left_quickly.connect(func() -> void: quick[0] += 1)
	_bus.get_stats().get_traits().add(BusTraits.Type.WARM_DRIVE)
	_bus.plot_course(RouteStop.at_planet(_near))
	_bus.plot_course(RouteStop.at_planet(_far), true)
	assert_bool(_step_until_docked()).is_true()
	_step_for(_bus.quick_time * 0.5)
	_bus.frameshift_held = true
	_step_for(_bus.charge_time * 0.25)
	assert_int(_bus.state).is_equal(FrameshiftBus.State.CHARGING)
	var charged := _bus.get_warmth()

	_bus.frameshift_held = false
	_step_for(STEP)

	# Back to waiting, warm with what it charged, and draining on with the warm time.
	assert_int(_bus.state).is_equal(FrameshiftBus.State.DOCKED)
	assert_float(_bus.get_warmth()).is_between(charged * 0.9, charged)
	assert_bool(_bus.drive.is_quick_stop()).is_true()
	_step_for(_bus.quick_time * 0.5)
	assert_float(_bus.get_warmth()).is_equal(0.0)
	assert_bool(_bus.drive.is_quick_stop()).is_false()
	_bus.frameshift_held = true
	assert_bool(_step_until(FrameshiftBus.State.FLYING)).is_true()
	assert_int(quick[0]).is_equal(0)


func test_the_quick_stop_holds_while_unloading_then_runs_out() -> void:
	_bus_at_home()
	_bus.get_stats().get_traits().add(BusTraits.Type.WARM_DRIVE)
	_bus.docked.connect(func(_planet: Planet) -> void: _bus.unloading = true)
	_bus.plot_course(RouteStop.at_planet(_near))
	_bus.plot_course(RouteStop.at_planet(_far), true)
	assert_bool(_step_until_docked()).is_true()
	_step_for(_bus.quick_time + 1.0)
	assert_float(_bus.get_warmth()).is_equal(1.0)
	assert_bool(_bus.drive.is_quick_stop()).is_true()

	_bus.unloading = false
	_step_for(_bus.quick_time + STEP)
	_bus.frameshift_held = true
	_step_for(STEP)

	assert_float(_bus.get_warmth()).is_equal(0.0)
	assert_bool(_bus.drive.is_quick_stop()).is_false()
	assert_int(_bus.state).is_equal(FrameshiftBus.State.CHARGING)


func _advance(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		_drive.advance(minf(STEP, left))
		left -= STEP


# A bus docked at a planet with two more to fly to, which the test steps itself, the
# Frameshift key held until it leaves.
func _bus_at_home() -> void:
	var space := auto_free(Node3D.new()) as Node3D
	add_child(space)
	var home := _planet(space, Vector3(0.0, 0.0, 0.0))
	_near = _planet(space, Vector3(6.0, 0.0, 0.0))
	_far = _planet(space, Vector3(6.0, 0.0, 6.0))
	_bus = (load(BUS) as PackedScene).instantiate() as FrameshiftBus
	_bus.start_planet = home
	space.add_child(_bus)
	_bus.set_process(false)
	_bus.frameshift_held = true


func _planet(parent: Node3D, at: Vector3) -> Planet:
	var planet := Planet.new()
	planet.orbit_radius = 0.0
	planet.orbit_period = 0.0
	planet.show_orbit = false
	planet.position = at
	parent.add_child(planet)
	return planet


func _step_for(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_bus._process(STEP)


func _step_until(state: FrameshiftBus.State) -> bool:
	for i: int in MAX_STEPS:
		_bus._process(STEP)
		if _bus.state == state:
			return true
	return false


func _step_until_docked() -> bool:
	return _step_until(FrameshiftBus.State.DOCKED)
