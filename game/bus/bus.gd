class_name FrameshiftBus
extends Node3D
## The Frameshift Bus. Docked, it floats beside its planet and moves with it. A course
## doesn't move it from a planet: the player charges the [FrameshiftDrive] by holding the
## Frameshift key for [member charge_time], the bus turning toward its next stop meanwhile,
## then it flies there. It passes through points in space and docks at every planet on its
## route, and holds still at a point in space that ends the route. Leaving a planet within
## [member quick_time] of the passengers getting off being off, unless towed in, is a quick
## stop. With the Warm drive the drive is warm meanwhile, cooling over that time, and a
## charge started warm takes [member warm_charge_time]. A new course in flight starts
## at once, with no charge, as does one in space up to [member warm_time] after stopping.
## Flying to a planet, it slows down as it nears it, then parks: it glides the last stretch
## and swings side-on, with its door toward the planet. It has docked once it is parked.
## Flying burns fuel from its [FuelTank] by distance. Run dry, it coasts to a stop unless
## [method tow_to] tows it, slowly and with no say over its route, to a planet.
## Overheating lets go of the Frameshift key and keeps the route: the bus coasts to a stop,
## and once its [member temperature] has cooled down a charge takes it on along the same
## route. While [member route_locked], the player can't change
## the route, and while [member grounded] it can't leave.
## It moves on the orbit plane, in global space, and faces its +Z.

## The bus docked at [param planet] after flying there and parking: the end of its route,
## or a planet stop on it. Not emitted for [member start_planet].
signal docked(planet: Planet)
## The tank ran dry in flight or in space. The route is cleared, so it coasts to a stop.
signal ran_out_of_fuel
## A tow from [method tow_to] docked at [param planet] and the tank is full again. Emitted
## before [signal docked].
signal towed(planet: Planet)
## The bus left a planet within [member quick_time] of its stop: a quick stop.
signal left_quickly

enum State { DOCKED, CHARGING, FLYING, HOLDING, PARKING }

# How close the bus flies to where it docks at a planet before it glides the rest of the
# way, and how close it gets to a point in space to arrive.
const DOCK_DISTANCE := 0.5
const STOP_DISTANCE := 0.05
# How fast a docked bus glides into place beside its planet: the share of the way left it
# covers per second. The flight brakes to the glide's speed, so the two join smoothly.
const DOCK_SMOOTHING := 2.0
# How fast a docked bus eases out of its swing side-on, per second.
const DOCK_TURN_EASE := 4.0
# How close to its dock point, and to side-on, a parking bus gets to count as parked.
const PARK_DISTANCE := 0.03
const PARK_ANGLE := 0.05
# Where the thrusters leave their trail, from the bus: at the nozzles, behind it.
const TRAIL_START := Vector3(0.0, -0.035, -0.45)
## About half the bus's length: how big it is when the camera frames it and when a click
## picks it.
const RADIUS := 0.45
## Where the door is, from the bus: on its -X side, which faces the planet when docked,
## at the front of the cabin, just behind the nose.
const DOOR := Vector3(-0.19, 0.03, 0.095)

## Where the bus starts docked. None starts it holding where it stands.
@export var start_planet: Planet
## Plays as the bus starts to park at a planet it flew to: from there on it docks there.
@export var dock_sound: AudioStream
## Seconds of holding the Frameshift key to leave, before upgrades: the CHARGE_TIME stat's base.
@export_range(0.1, 10.0, 0.1) var charge_time := 1.5:
	set(value):
		charge_time = value
		_stats.get_stat(BusStats.Type.CHARGE_TIME).base = value
## Seconds the drive stays warm after the bus stops in space: a course set later waits for a charge.
@export_range(0.0, 30.0, 0.1) var warm_time := 1.0
## Seconds after those getting off are off within which leaving a planet is a quick stop.
@export_range(0.0, 30.0, 0.1) var quick_time := 5.5:
	set(value):
		quick_time = value
		_drive.quick_time = value
## Seconds of holding a charge started warm would take from empty, with the Warm drive.
@export_range(0.0, 3.0, 0.05) var warm_charge_time := 0.5:
	set(value):
		warm_charge_time = value
		_drive.warm_charge_time = value
## Top speed before upgrades: the base of the MAX_SPEED stat ([method get_stats]). Planets
## orbit at under 0.5, so the bus can catch one.
@export_range(0.1, 20.0, 0.05) var max_speed := 1.2:
	set(value):
		max_speed = value
		_stats.get_stat(BusStats.Type.MAX_SPEED).base = value
## Speed gained or lost per second.
@export_range(0.1, 20.0, 0.05) var acceleration := 1.6
## Radians per second.
@export_range(0.1, 20.0, 0.1) var turn_speed := 2.0
## Towed, how much faster than its planet the bus goes, up to its top speed.
@export_range(0.05, 20.0, 0.05) var tow_speed := 0.4
## From a planet's surface to the bus's centre, docked.
@export_range(0.0, 5.0, 0.01) var dock_gap := 0.35
## From a planet's surface to the bus's centre while the drive charges: the bus pulls out
## from its dock so it has room to turn without its tail going through the planet.
@export_range(0.0, 5.0, 0.01) var charge_gap := 0.6
## How close the bus passes a stop before it heads for the next one.
@export_range(0.05, 5.0, 0.01) var pass_radius := 0.3

var state := State.HOLDING
## Which side of [member start_planet] the bus starts docked on: from the planet's centre
## toward the bus, on the orbit plane. Set it before the bus is ready.
var start_direction := Vector3.BACK
## Whether passengers are getting off or on. A charge starts and builds meanwhile, but a
## charged bus waits until they are done before it leaves. The scene that runs the
## passengers sets it.
var boarding := false
## Whether passengers are getting off. Meanwhile the stop's clock holds. The scene that
## runs the passengers sets it.
var unloading := false
## The last stop on the route, or null when there is no route.
var last_stop: RouteStop:
	get:
		return _route.back() if not _route.is_empty() else null
## Whether the player holds the Frameshift key. Docked or holding in space with a course,
## the drive charges while it is held and drains once let go. Leaving lets go, as does
## clearing the course.
var frameshift_held: bool:
	get:
		return _drive.held
	set(value):
		_drive.held = value
## The bus's temperature. The scene that knows where the star is drives it.
var temperature: BusTemperature:
	get:
		return %Temperature as BusTemperature
## The frameshift drive, for the scene to end a quick stop spent on research.
var drive: FrameshiftDrive:
	get:
		return _drive
## The fastest the bus may fly now. The scene that knows where the star is lowers it as the
## bus heads at the star, so it brakes to a stop short of it. INF leaves it to the route.
var speed_cap := INF
## Whether the player can't change the route, as through a tutorial trip, so the bus flies
## on to where it is headed: [method plot_course], [method remove_stop] and
## [method cancel_course] do nothing. Running dry still clears it.
var route_locked := false
## Whether the bus can't leave: no charge starts, and one under way stops. The player can
## still change the route.
var grounded := false:
	set(value):
		grounded = value
		if grounded and state == State.CHARGING:
			_stop_charge()

## The push someone on board feels. A knock on the bus goes in by [method FeltPush.jolt].
var felt_push := FeltPush.new()

var _route: Array[RouteStop] = []
var _drive := FrameshiftDrive.new(charge_time, quick_time, warm_charge_time)
var _stats := BusStats.new()
var _towing := false
# Whether the flight under way burns no fuel and the stop at its end is no quick one, as
# the way in from a stargate.
var _free := false
var _glide := DockGlide.new()
var _speed := 0.0
var _turn_rate := 0.0
var _holding_time := 0.0


# Sets the stats' bases from the exports' defaults. A value the scene sets comes later,
# through the export's setter.
func _init() -> void:
	_stats.get_stat(BusStats.Type.MAX_SPEED).base = max_speed
	_stats.get_stat(BusStats.Type.CHARGE_TIME).base = charge_time
	_drive.follow(_stats.get_stat(BusStats.Type.CHARGE_TIME))


func _ready() -> void:
	(%FuelTank as FuelTank).emptied.connect(_on_fuel_emptied)
	temperature.overheated.connect(_on_overheated)
	(%FuelTank as FuelTank).follow(_stats)
	rotation.y = PI * 0.5
	if start_planet:
		global_position = RouteStop.approach_point(start_planet, start_direction, dock_gap)
		_dock(start_planet, start_direction)
		rotation.y = _glide.get_heading()
	# Draws the route line once while SceneFlow's fade covers the screen, so its material
	# compiles now and not on the first click.
	%RouteLine.draw_route(
		PackedVector3Array([global_position, global_position + Vector3.LEFT]),
		PackedVector3Array([global_position + Vector3.LEFT])
	)
	await get_tree().process_frame
	_draw_route()


## Sets the route to [param stop], or with [param add] adds it to the end
## ([method RouteEditing.add]). In flight, or in space with the drive warm, the bus
## heads off at once; anywhere else, or while it cools down, it waits for the drive. Does
## nothing while towed, with an empty tank or while [member route_locked].
func plot_course(stop: RouteStop, add := false) -> void:
	if _towing or route_locked or (%FuelTank as FuelTank).is_empty():
		return
	# Parking, the flight is over but the stop at its end is still to come.
	if state != State.PARKING:
		_free = false
	if not add:
		_route.clear()
	RouteEditing.add(_route, stop)
	if _route.size() == 1 and stop.planet and stop.planet == _glide.planet:
		cancel_course()
		return
	if state == State.HOLDING and _holding_time <= warm_time and not temperature.is_cooling():
		state = State.FLYING


## Clears the route and lets go of the Frameshift key. A charging drive stops and the bus
## stays docked, or holds in space; in flight it slows to a stop where it is. Does nothing
## while towed or while [member route_locked].
func cancel_course() -> void:
	if not route_locked:
		_clear_course()


## Removes [param stop] from the route, wherever it is, with what
## [method RouteEditing.remove] takes along. With none left it is the same as
## [method cancel_course]. Does nothing while towed or while [member route_locked].
func remove_stop(stop: RouteStop) -> void:
	if _towing or route_locked:
		return
	RouteEditing.remove(_route, stop, _glide.planet if is_at_planet() else null)
	if _route.is_empty():
		_clear_course()


# What cancel_course does, also while the route is locked, as when the tank runs dry.
func _clear_course() -> void:
	if _towing:
		return
	_route.clear()
	_let_go()


# Overheated: the route stays, for a charge once it has cooled down.
func _on_overheated() -> void:
	if not _towing:
		_let_go()


func _let_go() -> void:
	_drive.held = false
	if state == State.CHARGING:
		_stop_charge()


## Tows the bus to [param planet], [member tow_speed] faster than the planet moves, where it
## docks with a full tank.
## The player can't change the route meanwhile.
func tow_to(planet: Planet) -> void:
	_towing = true
	_route = [RouteStop.at_planet(planet)]
	if state == State.HOLDING:
		state = State.FLYING


## Sends the bus from where it is straight to [param stop] at [param speed], with no
## charge, to dock there or come to rest: how it comes out of a jump to another system.
## With [param free] it burns no fuel until it gets there or its course changes, and
## docking there is no quick stop.
func fly_in(stop: RouteStop, speed: float, free := false) -> void:
	_free = free
	_drive.clear()
	_drive.held = false
	_glide.planet = null
	_route = [stop]
	_speed = speed
	state = State.FLYING


func is_towing() -> bool:
	return _towing


## The bus's stats and traits, where upgrades add their modifiers and unlock features.
func get_stats() -> BusStats:
	return _stats


## The bus's model, whose border shows while the pointer is over the bus.
func get_model() -> BusModel:
	return %Model as BusModel


## The bus's fuel tank.
func get_fuel_tank() -> FuelTank:
	return %FuelTank as FuelTank


## Every stop on the route still ahead, in order.
func get_route_stops() -> Array[RouteStop]:
	return _route.duplicate()


## The planet the bus is docked at, or null.
func get_docked_planet() -> Planet:
	return _glide.planet


## Whether the bus waits at a planet: docked, or charging to leave it.
func is_at_planet() -> bool:
	return state == State.DOCKED or (state == State.CHARGING and _glide.planet != null)


## Every planet on the route still ahead.
func get_route_planets() -> Array[Planet]:
	return RouteStop.planets_on(_route)


## The first planet on the route still ahead, or null when the route has none. While the
## bus parks, the planet it parks at.
func get_next_planet() -> Planet:
	if state == State.PARKING:
		return _glide.planet
	var first := _route.find_custom(RouteStop.is_planet)
	return _route[first].planet if first >= 0 else null


## How far the frameshift drive has charged, from 0 to 1. 0 when it isn't charging.
func get_charge_progress() -> float:
	return _drive.get_progress() if state == State.CHARGING else 0.0


## How warm the drive is at a planet, from 1 just docked to 0 cold. While a charge started
## warm builds, before it is let go, how far it has charged.
func get_warmth() -> float:
	if state == State.CHARGING and _drive.is_warm_charge():
		return _drive.get_progress()
	return _drive.get_warmth() if state == State.DOCKED else 0.0


## Whether the bus is braking into its next stop, a planet, or parking there: the end of a
## flight to it.
func is_docking() -> bool:
	if state == State.PARKING:
		return true
	if state != State.FLYING or _route.is_empty() or not _route[0].planet:
		return false
	var distance := (
		RouteStop.flat(_stop_position(_route[0], global_position) - global_position).length()
	)
	var glide := _glide_speed()
	return distance <= (_speed * _speed - glide * glide) / (2.0 * acceleration) + DOCK_DISTANCE


## Whether the bus is slowing to a stop in space after its course was cancelled or it
## overheated.
func is_stopping() -> bool:
	return state == State.FLYING and (_route.is_empty() or temperature.is_cooling())


## The push someone on board feels as the bus speeds up, brakes and turns, in units per
## second squared: +x toward the bus's right, +y forward. Braking pushes forward, turning
## left pushes right, and parking eases off a forward push as the bus glides to a stop.
## Following a planet while docked pushes nothing.
func get_felt_acceleration() -> Vector2:
	return felt_push.get_value()


## Seconds until the bus docks at [method get_next_planet], from where everything is now:
## the charge left (all of it while it waits for one), then the route's straight legs at
## top speed, with the speeding up and braking, then parking. Planets move and the bus
## turns, so it is an estimate. -1 with no planet ahead.
func estimate_time_to_next_planet() -> float:
	if not get_next_planet():
		return -1.0
	if state == State.PARKING:
		return DockGlide.park_seconds(RouteStop.flat(_dock_point() - global_position).length())
	var distance := FlightTime.to_first_planet(_route, global_position, dock_gap)
	var start_speed := _speed if state == State.FLYING else 0.0
	# It docks where the glide starts.
	var time := FlightTime.straight(
		maxf(distance - DOCK_DISTANCE, 0.0), start_speed, _glide_speed(), _top_speed(), acceleration
	)
	time += DockGlide.park_seconds(minf(distance, DOCK_DISTANCE))
	if state in [State.DOCKED, State.CHARGING, State.HOLDING]:
		time += _drive.get_time_left()
	return time


func _process(delta: float) -> void:
	if is_at_planet() and not unloading:
		_drive.wait(delta)
	match state:
		State.DOCKED:
			_follow_dock(delta)
			_face_dock_side(delta)
			_start_charge()
		State.CHARGING:
			_follow_dock(delta)
			_face_next_stop(delta)
			_drive.advance(delta)
			if _drive.is_charged() and not boarding:
				var quick := _drive.is_quick_stop()
				_undock()
				if quick:
					left_quickly.emit()
			elif _drive.is_drained():
				_stop_charge()
		State.PARKING:
			_follow_dock(delta)
			_face_dock_side(delta)
			if _glide.is_parked(dock_gap, rotation.y):
				_finish_docking()
		State.FLYING:
			_holding_time = 0.0
			_fly(delta)
		State.HOLDING:
			_turn_rate = 0.0
			_holding_time += delta
			_start_charge()
	_feel(delta)
	# The thrusters light up as the drive charges and burn in flight (not towed). With the
	# Warm drive they keep burning as the bus parks, then fade with the warmth.
	var warm := state == State.PARKING and _stats.get_traits().has(BusTraits.Type.WARM_DRIVE)
	var burning := (state == State.FLYING or warm) and not _towing
	var thrust := 1.0 if burning else maxf(get_charge_progress(), get_warmth())
	var still := state != State.FLYING
	var share := maxf(_speed / max_speed, 1.0) if burning else 1.0
	(%Model as BusModel).animate(delta, still, get_charge_progress(), _turn_rate, thrust, share)
	var burn := (%Model as BusModel).thrust if state == State.FLYING else 0.0
	(%ThrusterTrail as ThrusterTrail).advance(global_transform * TRAIL_START, burn, delta, share)
	_draw_route()


func _fly(delta: float) -> void:
	# Cooling down, it coasts to a stop, and a course set meanwhile waits for a charge.
	if _route.is_empty() or temperature.is_cooling():
		_speed = minf(move_toward(_speed, 0.0, acceleration * delta), speed_cap)
		_move(_speed * delta)
		_turn_rate = 0.0
		if _speed == 0.0:
			state = State.HOLDING
		return
	var stop := _route[0]
	var last := _route.size() == 1
	var target := _stop_position(stop, global_position)
	var to_target := RouteStop.flat(target - global_position)
	var distance := to_target.length()
	if stop.is_reached(distance, last, pass_radius):
		_route.pop_front()
		if stop.planet or last:
			_arrive(stop)
		return
	_turn_toward(to_target, delta)
	# Slow to a crawl while facing away, so the bus turns toward a stop behind it rather
	# than circling it.
	var facing := maxf(_forward().dot(to_target / distance), 0.0)
	var limit := minf(_top_speed(), speed_cap)
	if stop.planet:
		# Brakes to the glide's speed where the glide into the dock starts.
		var glide := _glide_speed()
		var braking := maxf(distance - DOCK_DISTANCE, 0.0)
		limit = minf(limit, sqrt(glide * glide + 2.0 * acceleration * braking))
	elif last:
		# Brakes so it comes to rest at the end of the route.
		limit = minf(limit, sqrt(2.0 * acceleration * distance))
	_speed = minf(move_toward(_speed, limit * facing * facing, acceleration * delta), speed_cap)
	_move(minf(_speed * delta, distance))


# Moves the bus forward, burning fuel unless it is towed or the flight is free.
func _move(distance: float) -> void:
	global_position += _forward() * distance
	if not _towing and not _free:
		(%FuelTank as FuelTank).burn(distance)


# At a planet it only drops the route and any charge: the player refuels there.
func _on_fuel_emptied() -> void:
	var in_space := not is_at_planet() and state != State.PARKING
	_clear_course()
	if in_space:
		ran_out_of_fuel.emit()


# Towed, tow_speed faster than the planet ahead moves now, so it always catches up.
func _top_speed() -> float:
	var planet := get_next_planet() if _towing else null
	var chase := planet.get_body_velocity().length() if planet else 0.0
	var top := _stats.get_stat(BusStats.Type.MAX_SPEED).get_value()
	return minf(chase + tow_speed, top) if _towing else top


# While charging, so the bus leaves the planet already facing where it goes.
func _face_next_stop(delta: float) -> void:
	if _route.is_empty():
		return
	var to_target := RouteStop.flat(_stop_position(_route[0], global_position) - global_position)
	if to_target.length_squared() > 1e-6:
		_turn_toward(to_target, delta)


# Docked, so the door on the bus's left faces the planet. Eases out at the end of the swing.
func _face_dock_side(delta: float) -> void:
	var previous := rotation.y
	var left := absf(angle_difference(rotation.y, _glide.get_heading()))
	var step := minf(turn_speed * delta, left * (1.0 - exp(-DOCK_TURN_EASE * delta)))
	rotation.y = rotate_toward(rotation.y, _glide.get_heading(), step)
	_turn_rate = angle_difference(previous, rotation.y) / delta if delta > 0.0 else 0.0


# The speed the bus glides into its dock at, from where the glide starts.
func _glide_speed() -> float:
	return minf(DOCK_SMOOTHING * DOCK_DISTANCE, _top_speed())


func _turn_toward(direction: Vector3, delta: float) -> void:
	var previous := rotation.y
	rotation.y = rotate_toward(rotation.y, atan2(direction.x, direction.z), turn_speed * delta)
	_turn_rate = angle_difference(previous, rotation.y) / delta if delta > 0.0 else 0.0


func _arrive(stop: RouteStop) -> void:
	_speed = 0.0
	_turn_rate = 0.0
	if not stop.planet:
		_free = false
		state = State.HOLDING
		return
	_dock(stop.planet, stop.get_side(global_position))
	state = State.PARKING
	if dock_sound:
		Audio.play_sfx(dock_sound)


# Parked side-on: the bus has docked. It waits there, course or not, for the drive. Towed
# in or in from a stargate, it is no quick stop.
func _finish_docking() -> void:
	state = State.DOCKED
	_drive.begin_stop(not _towing and not _free, _stats.get_traits().has(BusTraits.Type.WARM_DRIVE))
	_free = false
	if _towing:
		_towing = false
		(%FuelTank as FuelTank).fill()
		towed.emit(_glide.planet)
	docked.emit(_glide.planet)


func _dock(planet: Planet, direction: Vector3) -> void:
	_glide.dock(planet, direction, global_position)
	state = State.DOCKED


# Starts a charge while the key is held with a course set, passengers boarding or not,
# unless it cools down.
func _start_charge() -> void:
	if grounded:
		return
	if _drive.held and not _route.is_empty() and not temperature.is_cooling():
		state = State.CHARGING
		_drive.start()


# Drained or cancelled: the bus waits where it was, docked or holding in space.
func _stop_charge() -> void:
	_drive.clear()
	state = State.DOCKED if _glide.planet else State.HOLDING


func _undock() -> void:
	_drive.clear()
	_drive.held = false
	_drive.end_stop()
	_glide.planet = null
	state = State.FLYING if not _route.is_empty() else State.HOLDING


# Glides toward the dock point, measured from the planet, so the bus keeps up with a
# moving planet without lagging behind it.
func _follow_dock(delta: float) -> void:
	_turn_rate = 0.0
	if _glide.planet:
		global_position = _glide.follow(delta, _dock_gap())


func _dock_point() -> Vector3:
	return _glide.get_point(_dock_gap())


func _dock_gap() -> float:
	return charge_gap if state == State.CHARGING else dock_gap


func _stop_position(stop: RouteStop, from: Vector3) -> Vector3:
	return stop.get_target(from, dock_gap)


# Parking, the bus moves by its glide, measured from the planet.
func _feel(delta: float) -> void:
	var velocity := _glide.velocity if state == State.PARKING else _forward() * _speed
	felt_push.feel(velocity, _forward(), delta)


# The line through the route still ahead.
func _draw_route() -> void:
	(%RouteLine as RouteLine).draw_stops(global_position, _route, _forward())


func _forward() -> Vector3:
	return RouteStop.flat(global_basis.z).normalized()
