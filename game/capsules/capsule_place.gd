class_name CapsulePlace
## Where a new capsule may appear in a star system: between its heat zone and the edge the
## camera stops at, clear of the planets and away from the bus ([CapsuleField]).

## Units clear of the heat zone's edge, and inside the edge the camera stops at, that a
## capsule appears.
const ZONE_MARGIN := 1.5
const EDGE_MARGIN := 1.0
## Units clear of a planet's surface, and from the bus, that a capsule appears.
const PLANET_CLEARANCE := 1.5
const BUS_CLEARANCE := 5.0
## How many places a new capsule tries before it waits for the next roll.
const TRIES := 12


## Somewhere open in [param system] for a new capsule, with the bus at [param bus_at], or
## null when no try finds one.
static func find(system: StarSystem, bus_at: Vector3, rng: RandomNumberGenerator) -> Variant:
	var centre := system.global_position
	var inner := system.zone_radius + ZONE_MARGIN
	var outer := maxf(system.bounds_radius - EDGE_MARGIN, inner)
	for i: int in TRIES:
		var angle := rng.randf() * TAU
		# Even over the ring's area, not crowded toward its middle.
		var radius := sqrt(rng.randf_range(inner * inner, outer * outer))
		var at := Vector3(centre.x + cos(angle) * radius, 0.0, centre.z + sin(angle) * radius)
		if is_open(at, system, bus_at):
			return at
	return null


## Whether [param at] on the orbit plane is far enough from the bus at [param bus_at] and
## from every planet of [param system].
static func is_open(at: Vector3, system: StarSystem, bus_at: Vector3) -> bool:
	if at.distance_to(Vector3(bus_at.x, 0.0, bus_at.z)) < BUS_CLEARANCE:
		return false
	for planet: Planet in system.get_planets():
		var body := planet.get_body_global_position()
		var flat := Vector3(body.x, 0.0, body.z)
		if at.distance_to(flat) < planet.get_body_radius() + PLANET_CLEARANCE:
			return false
	return true
