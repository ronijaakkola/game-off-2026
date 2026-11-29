extends GdUnitTestSuite
## Where a warp quest's row in the goal panel shows the way to: the planet of the shown gate
## nearest the bus, since going through either gate completes it.

const BUS := "res://game/bus/bus.tscn"


func test_the_way_goes_to_the_nearest_shown_gate() -> void:
	var system := auto_free(StarSystem.new()) as StarSystem
	add_child(system)
	var near := _gated_planet(system, 4.0)
	var far := _gated_planet(system, 12.0)
	var hidden := _gated_planet(system, 9.0)
	WarpGate.of(hidden).visible = false
	var bus := auto_free(load(BUS).instantiate()) as FrameshiftBus
	add_child(bus)
	await await_idle_frame()
	await await_idle_frame()
	var quest := WarpQuest.new()
	bus.global_position = near.get_body_global_position()
	assert_object(quest.get_way(bus)).is_same(near)
	bus.global_position = hidden.get_body_global_position()
	assert_object(quest.get_way(bus)).is_same(far)


func _gated_planet(system: StarSystem, radius: float) -> Planet:
	var planet := Planet.new()
	planet.orbit_radius = radius
	planet.show_orbit = false
	system.add_child(planet)
	var gate := WarpGate.new()
	gate.planet = planet
	system.add_child(gate)
	return planet
