extends RefCounted
## How the scripted player flies round the star of the system the bus works in. When the
## straight way to the next planet crosses the hot zone, now or as the planet moves, a
## waypoint goes beyond the heat zone's edge: hugging the hot zone's edge for long
## overheats in the outer zone. After an overheat, the same course again once the cooldown
## is over, charged at once. Where asteroid fields lie across the way, the course threads
## a gap in each, the one that makes it shortest, where the gap will be by the time the bus
## gets there, unless the policy has it ram the fields in that system.

## How far outside the hot zone's edge a leg must pass.
const HOT_ZONE_MARGIN := 0.5
## How far outside the heat zone's edge a waypoint round it goes.
const HEAT_ZONE_MARGIN := 0.3
## How far past the band's edges the waypoints either end of a gap go.
const GAP_MARGIN := 0.8
## Seconds the bus takes to get going, on top of flying, when guessing where a gap will be.
const GAP_LEAD := 1.5
## How far apart the points tested along a leg for rocks are.
const ROCK_STEP := 0.25

## Star systems, by name in any case ("Sol" or "sol"), whose asteroid fields the player flies
## straight through, as if they weren't there: the policy's "ram_asteroids".
var ram_asteroids: Array = []

var _bus: FrameshiftBus
var _star_map: StarMap
# The planet the course goes to, and whether it overheated since the course was set.
var _heading_to: Planet
var _overheated := false


func _init(bus: FrameshiftBus, star_map: StarMap) -> void:
	_bus = bus
	_star_map = star_map
	bus.temperature.overheated.connect(func() -> void: _overheated = true)


## Sets a course to [param planet], round the hot zone when the straight leg crosses it.
## In flight, as for a quest, the bus turns there at once.
func plot(planet: Planet) -> void:
	_heading_to = planet
	_bus.plot_course(RouteStop.at_planet(planet))
	_through_gap(planet)
	steer()


## Every frame away from a planet: a course again after an overheat, and a waypoint when
## the leg to the planet ahead has come to cross the hot zone.
func steer() -> void:
	if _overheated and not _bus.temperature.is_cooling():
		_overheated = false
		plot(_heading_to)
		_bus.frameshift_held = true
		return
	var stops := _bus.get_route_stops()
	if stops.size() != 1 or not stops[0].planet or _bus.is_towing():
		return
	var star := (_star_map.get_current().get_node(^"Star") as Node3D).global_position
	var to := stops[0].get_target(_bus.global_position, _bus.dock_gap)
	var temperature := _bus.temperature
	var clear := temperature.hot_zone_radius + HOT_ZONE_MARGIN
	var out := temperature.zone_radius + HEAT_ZONE_MARGIN
	var from := RouteStop.flat(_bus.global_position - star)
	var via: Variant = around(from, RouteStop.flat(to - star), clear, out)
	if via != null:
		# Round the other side when that meets the planet sooner, rather than chasing it
		# round the star.
		var moving := RouteStop.flat(stops[0].planet.get_body_velocity())
		var other: Variant = around(from, RouteStop.flat(to - star), clear, out, -(via as Vector3))
		if _way_round(from, other, to - star, moving) < _way_round(from, via, to - star, moving):
			via = other
		# Adding a stop puts it on the end, so the waypoint goes first and the planet after.
		_bus.plot_course(RouteStop.at_point(star + (via as Vector3)))
		_bus.plot_course(stops[0], true)


## How far a course to [param planet] flies from where the bus is: straight, or round the
## star's hot zone when the straight leg crosses it, as [method plot] sets it. The longer of
## the way to where the planet is, which the course is set by, and to where it will be by
## the time the bus gets there, so a chase round the star counts.
func way_to(planet: Planet) -> float:
	var from := _bus.global_position
	var now := planet.get_body_global_position()
	var moving := RouteStop.flat(planet.get_body_velocity())
	var length := _way_through(from, now)
	var ahead := length
	# Twice, since where the planet will be moves how far it is.
	for i: int in 2:
		ahead = _way_through(from, now + moving * (ahead / _bus.max_speed + GAP_LEAD))
	return maxf(length, ahead)


# How far it is from [param from] to [param to], round the hot zone where the straight leg
# crosses it.
func _way_through(from: Vector3, to: Vector3) -> float:
	var points: Array[Vector3] = [from]
	points.append_array(_round_star(from, to))
	points.append(to)
	var length := 0.0
	for i: int in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	return length


## The waypoint that keeps a leg from [param from] to [param to] at least [param clear]
## from the star, both relative to the star on the orbit plane, or null when the straight
## leg already does. It goes at least [param out] from the star, beyond where the leg comes
## nearest it, and further until neither leg crosses. [param towards] picks the side of the
## star it goes round instead.
static func around(
	from: Vector3, to: Vector3, clear: float, out: float, towards := Vector3.ZERO
) -> Variant:
	if not _crosses(from, to, clear):
		return null
	var nearest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, from, to)
	var side := nearest.normalized()
	if nearest.length() < 0.01:
		side = (to - from).cross(Vector3.UP).normalized()
	if towards != Vector3.ZERO:
		side = towards.normalized()
	var radius := maxf(out, clear)
	while (
		radius < clear * 4.0
		and (_crosses(from, side * radius, clear) or _crosses(side * radius, to, clear))
	):
		radius += 0.25
	return side * radius


# How far the bus flies from [param from] by [param via] to a planet now at [param to],
# moving at [param moving], where it will be by then.
func _way_round(from: Vector3, via: Variant, to: Vector3, moving: Vector3) -> float:
	if via == null:
		return INF
	var point := via as Vector3
	var seconds := (from.distance_to(point) + point.distance_to(to)) / _bus.max_speed
	return from.distance_to(point) + point.distance_to(to + moving * seconds)


# Whether the leg from a to b passes within clear of the star between its ends. A leg
# nearest the star at an end only heads in or out, as from an overheat or into Ember.
static func _crosses(a: Vector3, b: Vector3, clear: float) -> bool:
	var nearest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, a, b)
	return (
		nearest.length() < clear
		and not nearest.is_equal_approx(a)
		and not nearest.is_equal_approx(b)
	)


# With asteroid fields between the bus and [param planet], waypoints either end of a gap in
# each, field after field, the gap that makes the way shortest, with no leg to a gap among
# rocks. A field with no such gap is flown through. Nothing in a star system named in
# [member ram_asteroids].
func _through_gap(planet: Planet) -> void:
	var system := _star_map.get_current()
	var rammed := ram_asteroids.map(func(name: Variant) -> String: return str(name).to_lower())
	if system.display_name.to_lower() in rammed or _bus.get_route_stops().size() != 1:
		return
	var all: Array[AsteroidField] = []
	all.assign(system.find_children("*", "AsteroidField", true, false))
	# The fields still to thread; the legs keep out of every field's rocks, passed or not.
	var fields: Array[AsteroidField] = all.duplicate()
	var to := planet.get_body_global_position()
	var way: Array[Vector3] = [_bus.global_position]
	# How far the bus has flown by the start of the leg, so later gaps are timed too.
	var flown := 0.0
	while not fields.is_empty():
		var field := _first_in_way(fields, way[-1], to)
		if not field:
			break
		fields.erase(field)
		var others: Array[AsteroidField] = []
		others.assign(all.filter(func(other: AsteroidField) -> bool: return other != field))
		var leg := _best_gap(field, others, way[-1], to, flown)
		if leg.is_empty():
			continue
		for point: Vector3 in leg:
			flown += way[-1].distance_to(point)
			way.append(point)
	if way.size() == 1:
		return
	way.append_array(_round_star(way[-1], to))
	var stop := _bus.get_route_stops()[0]
	_bus.plot_course(RouteStop.at_point(way[1]))
	for point: Vector3 in way.slice(2):
		_bus.plot_course(RouteStop.at_point(point), true)
	_bus.plot_course(stop, true)


# Of [param fields], the one whose rocks the straight leg from [param from] to [param to]
# reaches first, or null when it crosses none.
static func _first_in_way(
	fields: Array[AsteroidField], from: Vector3, to: Vector3
) -> AsteroidField:
	var steps := maxi(ceili(from.distance_to(to) / ROCK_STEP), 1)
	for i: int in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		for field: AsteroidField in fields:
			if _in_rocks(field, at):
				return field
	return null


# The way from [param from] through the gap in [param field] that makes the way to
# [param to] shortest, round the star where it must, to just past the gap's far end. Empty
# when no gap's legs keep out of the rocks of it and of [param others].
func _best_gap(
	field: AsteroidField, others: Array[AsteroidField], from: Vector3, to: Vector3, flown: float
) -> Array[Vector3]:
	var best := INF
	var way: Array[Vector3] = []
	for i: int in field.belt.gap_angles.size():
		var ends := _gap_ends(field, i, from, flown)
		if _hits_rocks(field, from, ends[0]) or _hits_rocks(field, ends[1], to):
			continue
		if others.any(func(other: AsteroidField) -> bool: return _hits_rocks(other, from, ends[0])):
			continue
		var points: Array[Vector3] = [from]
		points.append_array(_round_star(from, ends[0]))
		points.append_array(ends)
		points.append_array(_round_star(ends[1], to))
		points.append(to)
		var length := 0.0
		for j: int in points.size() - 1:
			length += points[j].distance_to(points[j + 1])
		if length < best:
			best = length
			way.assign(points.slice(1, points.find(ends[1]) + 1))
	return way


# The waypoint round the star between [param a] and [param b], or none when the straight
# leg already keeps clear of the hot zone.
func _round_star(a: Vector3, b: Vector3) -> Array[Vector3]:
	var star := (_star_map.get_current().get_node(^"Star") as Node3D).global_position
	var temperature := _bus.temperature
	var clear := temperature.hot_zone_radius + HOT_ZONE_MARGIN
	var out := temperature.zone_radius + HEAT_ZONE_MARGIN
	var via: Variant = around(RouteStop.flat(a - star), RouteStop.flat(b - star), clear, out)
	if via == null:
		return []
	return [star + (via as Vector3)]


# The points just outside the band either end of the gap at [param index], where the gap
# will be once the bus gets there from [param from], [param flown] units into the course:
# the near end first.
func _gap_ends(field: AsteroidField, index: int, from: Vector3, flown := 0.0) -> Array[Vector3]:
	var belt := field.belt
	var centre := field.global_position
	var outside := RouteStop.flat(from - centre).length() > belt.outer_radius
	var radii := [belt.outer_radius + GAP_MARGIN, belt.inner_radius - GAP_MARGIN]
	if not outside:
		radii.reverse()
	var turn := TAU / field.orbit_period if field.orbit_period != 0.0 else 0.0
	var ends: Array[Vector3] = []
	var direction := field.global_basis * AsteroidBelt.get_gap_direction(belt.gap_angles[index])
	direction = RouteStop.flat(direction).normalized()
	for radius: float in radii:
		var point := centre + direction * radius
		# Twice, since where the gap will be moves how far it is.
		for i: int in 2:
			var seconds := (flown + from.distance_to(point)) / _bus.max_speed + GAP_LEAD
			point = centre + direction.rotated(Vector3.UP, turn * seconds) * radius
		ends.append(point)
	return ends


# Whether the straight leg from [param a] to [param b] passes among the field's rocks.
static func _hits_rocks(field: AsteroidField, a: Vector3, b: Vector3) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / ROCK_STEP), 1)
	for i: int in steps + 1:
		if _in_rocks(field, a.lerp(b, float(i) / steps)):
			return true
	return false


# Whether [param point] is among the field's rocks, short of its gaps.
static func _in_rocks(field: AsteroidField, point: Vector3) -> bool:
	var at := field.to_local(point)
	return field.belt.is_in_band(at, -field.clearance) and not field.belt.is_in_gap(at)
