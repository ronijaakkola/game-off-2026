class_name WayHome
extends RefCounted
## The [Tutorial]'s way home from the destination, with nobody waiting there: the player
## sets the course home and charges the drive, and a moment into the flight a capsule
## holding [constant TutorialRules.CAPSULE_CREDITS] credits appears on a spot above home,
## toward the destination ([method get_spot]), holding still. The bus holds still where it
## is ([method TutorialRules.freeze_bus]) until the player reroutes to the capsule, so they
## learn a course can change in flight. It flies there, collecting it, then, holding in
## space, the player sets the course home again and it flies on, docking where the bus
## started, on the side facing the destination ([method get_home]).
## Each course has a card ([method get_card]) with a ring: home, on through the charge, the
## capsule, then home. Only those can be the course, a click near the spot sets it in the
## spot's middle, and once set the course locks, so the one thing left is to frameshift.
## Held at the spot, the drive stays warm, so the course home leaves at once, with no
## charge. The whole way is set to burn [constant FUEL] of the tank.

enum Part { COURSE, LEAVE, FLY_OUT, SPOT, FLY_SPOT, HOME, FLY_HOME }

## The share of the tank the way home burns.
const FUEL := 0.75
## Where the spot is from home's centre, on the orbit plane: this far toward the
## destination, and this far up the screen.
const SPOT_ALONG := 6.0
const SPOT_UP := 5.0
## How far from the spot a right click still sets the waypoint, in units.
const SPOT_REACH := 1.5
## The size of the ring round the capsule on the spot, as the radius of a ball, in units.
const SPOT_RADIUS := 0.5
## How far the bus flies from the destination before the capsule appears, in units.
const OUT_DISTANCE := 2.0

var _tutorial: Tutorial
var _rules: TutorialRules
var _part := Part.COURSE
# Up the screen, on the orbit plane: the way the camera faces.
var _up: Vector3
# Where the bus left from.
var _left_at: Vector3


func _init(tutorial: Tutorial, rules: TutorialRules) -> void:
	_tutorial = tutorial
	_rules = rules
	var facing := -tutorial.get_viewport().get_camera_3d().global_basis.z
	_up = RouteStop.flat(facing).normalized()


## The spot the capsule holds still on, on the orbit plane.
func get_spot() -> Vector3:
	var home := RouteStop.flat(_tutorial.home.get_body_global_position())
	var away := RouteStop.flat(_tutorial.destination.get_body_global_position()) - home
	return home + away.normalized() * SPOT_ALONG + _up * SPOT_UP


## The stop home, docking on the side the bus started docked on, where the course in from
## the spot doesn't round home to its far side.
func get_home() -> RouteStop:
	var stop := RouteStop.at_planet(_tutorial.home)
	stop.side = _tutorial.bus.start_direction
	return stop


## Puts the capsule on the spot, and holds the bus still until the player reroutes to it.
func drop_capsule() -> void:
	_tutorial.capsules.place(get_spot(), TutorialRules.CAPSULE_CREDITS)
	_rules.freeze_bus(true)
	_part = Part.SPOT


## The stop to add for the player's click on [param stop], or null when they may not: home,
## then a point near the spot, as the spot itself, then home again.
func fit(stop: RouteStop) -> RouteStop:
	match _part:
		Part.COURSE, Part.HOME:
			return get_home() if stop.planet == _tutorial.home else null
		Part.SPOT:
			var near := RouteStop.flat(stop.point).distance_to(get_spot()) <= SPOT_REACH
			return RouteStop.at_point(get_spot()) if not stop.planet and near else null
	return null


## Every frame of the way home: moves on through its parts, locks a course once it is set,
## and keeps the card on what it asks for.
func update() -> void:
	var t := _tutorial
	var bus := t.bus
	var flying := bus.state == FrameshiftBus.State.FLYING
	var stops := bus.get_route_stops()
	match _part:
		Part.COURSE:
			if not stops.is_empty():
				_part = Part.LEAVE
		Part.LEAVE:
			if flying:
				_left_at = RouteStop.flat(bus.global_position)
				_set_burn()
				_part = Part.FLY_OUT
			elif stops.is_empty():
				_part = Part.COURSE
		Part.FLY_OUT:
			if RouteStop.flat(bus.global_position).distance_to(_left_at) >= OUT_DISTANCE:
				drop_capsule()
		Part.SPOT:
			if not stops.is_empty() and not stops[-1].planet:
				# Added with the queue key held, the spot would come after home: it replaces
				# the route instead, so the bus flies straight there.
				if stops.size() > 1:
					bus.plot_course(RouteStop.at_point(get_spot()))
				_rules.freeze_bus(false)
				_set_burn()
				_part = Part.FLY_SPOT
		Part.FLY_SPOT:
			if bus.state == FrameshiftBus.State.HOLDING:
				_part = Part.HOME
		Part.HOME:
			if flying:
				_part = Part.FLY_HOME
	# Set, a course is kept: the one thing left is to frameshift. Held for the capsule, the
	# course home can be changed, so the click on the capsule lands.
	bus.route_locked = _part != Part.SPOT and not bus.get_route_stops().is_empty()
	# Waiting at the spot, the drive stays warm, so setting the course home leaves at once.
	_rules.hold_warm(_part == Part.HOME)
	var camera := t.get_viewport().get_camera_3d()
	var home := t.home
	t.guide.target_rect = (
		ScreenPick.square_around(camera, get_spot(), SPOT_RADIUS)
		if _part in [Part.SPOT, Part.FLY_SPOT]
		else ScreenPick.square_around(
			camera, home.get_body_global_position(), home.get_body_radius()
		)
	)


## The card the part asks for, by its name in [constant TutorialCards.CARDS], or empty for
## none.
func get_card() -> String:
	match _part:
		Part.COURSE, Part.LEAVE:
			return "COURSE_HOME"
		Part.SPOT:
			return "SPOT"
		Part.HOME:
			return "HOME"
	return ""


## Whether the bus has flown home and docked there.
func is_home() -> bool:
	var bus := _tutorial.bus
	var docked := bus.is_at_planet() and bus.get_docked_planet() == _tutorial.home
	return _part == Part.FLY_HOME and docked


# The way left, from where the bus is through the spot to home, burns what is left of FUEL
# of the tank, which was full as it left the destination.
func _set_burn() -> void:
	var bus := _tutorial.bus
	var from := RouteStop.flat(bus.global_position)
	var spot := get_spot()
	var dock := get_home().get_target(spot, bus.dock_gap)
	var share := bus.get_fuel_tank().get_fraction() - (1.0 - FUEL)
	_rules.set_burn(share, from.distance_to(spot) + spot.distance_to(dock))
