extends RefCounted
## How the scripted player uses what research puts on the bus, by the policy, and what it
## counts of it. Each can be switched off, to measure what it is worth:
## "shield": "auto" (the default) raises the shield (Heat shielding) in flight while the bus
## is in the star's heat zone with the temperature within [constant HEAT_MARGIN] of
## uncomfortable, or is about to fly among an asteroid field's rocks, and lowers it once
## neither holds; "rocks" raises it for the rocks only; "never" leaves it down.
## "honk": "dock" (the default) honks once as the bus docks, so the line there may gain
## someone before the player picks; "always" also honks in flight whenever a planet is in
## the horn's reach, at most every [constant HONK_EVERY] seconds; "never" doesn't.
## "express": "drop" (the default) drops a passenger off as soon as Express service offers
## it, and still docks there to pick up; "skip" drops off too, and when nobody else on
## board gets off at the planet ahead, no quest or VIP stops there and someone on board goes
## elsewhere, flies on to the nearest of those planets instead of docking; "never" docks as
## before.
## "capsule_max_detour" (units, 4 by default, 0 for none): as the course is set at a dock,
## the capsule adrift that adds least to the way to the next planet goes on the course
## first, if that is within the limit, it will still drift there by then, neither leg
## crosses the hot zone or the rocks, and the tank holds the way by it with the margin a
## dock decision refuels by ([constant Player.FUEL_MARGIN]).
## Fuel is pumped by holding the dock's fuel button, so a fill takes the pump's time, as
## Faster pumps and the Pit crew have it.

const Detour := preload("res://tools/balance/detour.gd")
const Player := preload("res://tools/balance/player.gd")
## How many degrees under uncomfortable the shield goes up in the heat zone.
const HEAT_MARGIN := 4.0
## How far ahead of the bus, in units, the rocks are looked for.
const ROCK_LOOK_AHEAD := 1.0
## Seconds between honks in flight, with "honk": "always".
const HONK_EVERY := 2.0
## Seconds after which the fuel button is let go whatever, so a fill never holds the bus.
const PUMP_GIVE_UP := 20.0
## Seconds of flight a capsule must still have left after the bus gets to it.
const CAPSULE_LEEWAY := 3.0

## Honks, and how many joined a line for them; passengers dropped off, and the stops that
## saved; capsules collected and what they paid; Tim's gadgets given; seconds the shield
## was up in flight.
var honks := 0
var honk_joins := 0
var drop_offs := 0
var skipped_stops := 0
var capsules := 0
var capsule_credits := 0
var capsule_points := 0
var gadgets: Array[String] = []
var shield_seconds := 0.0
## Whether a passenger is being dropped off now, so their delivery is counted as one.
var dropping := false
## What happened since the last dock decision, for a player who decides turn by turn.
var news: Array[String] = []

var _policy: Dictionary
var _bus: FrameshiftBus
var _cabin: Cabin
var _waiting: WaitingPassengers
var _star_map: StarMap
var _giver: QuestGiver
var _shield: BusShield
var _horn: BusHorn
var _express: ExpressService
var _field: CapsuleField
var _fuel_button: BaseButton
var _detour: Detour
var _since_honk := INF
var _pumping := 0.0
# Whether a capsule is being collected this frame, so what the ledger gains is its.
var _collecting := false


func _init(policy: Dictionary, system: SolarSystem, detour: Detour, seed_value: int) -> void:
	_policy = policy
	_detour = detour
	_bus = system.get_node(^"%Bus") as FrameshiftBus
	_cabin = system.get_node(^"%Cabin") as Cabin
	_waiting = system.get_node(^"%WaitingPassengers") as WaitingPassengers
	_star_map = system.get_node(^"%StarMap") as StarMap
	_giver = system.get_node(^"%QuestGiver") as QuestGiver
	_shield = system.get_node(^"BusShield") as BusShield
	_horn = system.get_node(^"BusHorn") as BusHorn
	# The horn's dice are its own and unseeded: the same seed must play the same game.
	_horn._rng.seed = seed_value
	_express = system.get_node(^"ExpressService") as ExpressService
	_field = system.get_node(^"%CapsuleField") as CapsuleField
	_field.collected.connect(_on_collected)
	var panel := system.get_node(^"%DockPanel") as DockPanel
	_fuel_button = panel.get_node(^"%FuelButton") as BaseButton
	var ledger := system.get_ledger()
	ledger.credits_earned.connect(
		func(amount: int) -> void: capsule_credits += amount if _collecting else 0
	)
	ledger.research_earned.connect(
		func(amount: int) -> void: capsule_points += amount if _collecting else 0
	)
	var tim := system.get_node(^"TimGadgets") as TimGadgets
	tim.given.connect(
		func(gadget: Gadget) -> void:
			gadgets.append(gadget.title)
			news.append("Major Tim left a gadget on the bus: %s" % gadget.title)
	)


## Every frame the game runs: the shield and the horn, and drop-offs in flight.
func tick(delta: float) -> void:
	_since_honk += delta
	var flying := _bus.state == FrameshiftBus.State.FLYING and not _bus.is_towing()
	_steer_shield(flying)
	if _shield.is_up() and flying:
		shield_seconds += delta
	if _pumping > 0.0:
		_pumping += delta
		if _pumping > PUMP_GIVE_UP:
			stop_pumping()
	if not flying:
		return
	if str(_policy.get("honk", "dock")) == "always" and _since_honk >= HONK_EVERY:
		if _planet_in_reach():
			_honk()
	_drop_off()


## The bus docked: a honk, by the policy.
func on_docked() -> void:
	if str(_policy.get("honk", "dock")) != "never":
		_honk()


## Holds the dock's fuel button until the pump stops: the tank is full, or the credits run
## out.
func pump() -> void:
	_fuel_button.button_down.emit()
	_pumping = 0.0001


## Whether the fuel button is still held, so the drive waits.
func is_pumping() -> bool:
	if _pumping > 0.0 and not _fuel_button.is_held():
		stop_pumping()
	return _pumping > 0.0


func stop_pumping() -> void:
	_pumping = 0.0
	if _fuel_button.is_held():
		_fuel_button.button_up.emit()


## With the course just set to [param planet] from a dock: the capsule worth a detour, if
## any, goes on the course first.
func detour_for_capsule(planet: Planet) -> void:
	var limit := float(_policy.get("capsule_max_detour", 4.0))
	var stops := _bus.get_route_stops()
	if limit <= 0.0 or stops.size() != 1 or not _field.enabled:
		return
	var from := RouteStop.flat(_bus.global_position)
	var to := RouteStop.flat(planet.get_body_global_position())
	var best := limit
	var best_at: Variant = null
	# What the tank will hold as the bus leaves: full, when the pump is filling it.
	var tank := _bus.get_fuel_tank()
	var fuel := tank.capacity if is_pumping() else tank.fuel
	var way := _detour.way_to(planet)
	for capsule: Capsule in _field.get_capsules():
		var at := capsule.get_flat_position()
		var extra := from.distance_to(at) + at.distance_to(to) - from.distance_to(to)
		var reach := _bus.charge_time + from.distance_to(at) / _bus.max_speed + CAPSULE_LEEWAY
		if extra > best or capsule.seconds_left < reach or not _is_clear(from, at, to):
			continue
		if (way + extra) * Player.FUEL_MARGIN * tank.get_burn_per_unit() > fuel:
			continue
		best = extra
		best_at = at
	if best_at == null:
		return
	var stop := stops[0]
	_bus.plot_course(RouteStop.at_point(best_at as Vector3))
	_bus.plot_course(stop, true)


## What was counted, as plain data.
func report() -> Dictionary:
	return {
		"honks": honks,
		"honk_joins": honk_joins,
		"drop_offs": drop_offs,
		"skipped_stops": skipped_stops,
		"capsules": capsules,
		"capsule_credits": capsule_credits,
		"capsule_points": capsule_points,
		"gadgets": gadgets,
		"shield_seconds": snappedf(shield_seconds, 0.1),
	}


func _steer_shield(flying: bool) -> void:
	if not _shield.is_fitted():
		return
	var wanted := flying and _wants_shield()
	if wanted and _shield.is_ready():
		_shield.raise()
	elif not wanted and _shield.is_up():
		_shield.lower()


func _wants_shield() -> bool:
	var mode := str(_policy.get("shield", "auto"))
	if mode == "never":
		return false
	if _rocks_ahead():
		return true
	if mode != "auto":
		return false
	var temperature := _bus.temperature
	var star := (_star_map.get_current().get_node(^"Star") as Node3D).global_position
	var distance := RouteStop.flat(_bus.global_position - star).length()
	return (
		distance < temperature.zone_radius
		and temperature.temperature >= temperature.comfortable_temperature - HEAT_MARGIN
	)


func _rocks_ahead() -> bool:
	var stops := _bus.get_route_stops()
	if stops.is_empty():
		return false
	var from := _bus.global_position
	var target := stops[0].get_target(from, _bus.dock_gap)
	var ahead := from + (target - from).limit_length(ROCK_LOOK_AHEAD)
	for field: Node in _star_map.get_current().find_children("*", "AsteroidField", true, false):
		var rocks := field as AsteroidField
		if rocks.is_bus_in_rocks() or Detour._hits_rocks(rocks, from, ahead):
			return true
	return false


func _planet_in_reach() -> bool:
	var at := RouteStop.flat(_bus.global_position)
	for planet: Planet in _star_map.get_active_planets():
		if at.distance_to(RouteStop.flat(planet.get_body_global_position())) <= BusHorn.REACH:
			return true
	return false


func _honk() -> void:
	if not _horn.is_ready():
		return
	var before := _waiting_total()
	_horn.honk()
	_horn.release()
	_since_honk = 0.0
	honks += 1
	var joined := _waiting_total() - before
	honk_joins += maxi(joined, 0)
	if joined > 0:
		news.append("Honked, and %d joined a line" % joined)


func _waiting_total() -> int:
	var total := 0
	for planet: Planet in _star_map.get_active_planets():
		total += _waiting.count_at(planet)
	return total


func _drop_off() -> void:
	var mode := str(_policy.get("express", "drop"))
	if mode == "never":
		return
	var dropped_at: Planet
	for passenger: Passenger in _cabin.get_passengers():
		if not _express.can_drop(passenger):
			continue
		var planet := passenger.destination
		dropping = true
		var dropped := _express.drop(passenger)
		dropping = false
		if dropped:
			drop_offs += 1
			dropped_at = planet
			news.append("Dropped %s off near %s" % [passenger.name, planet.display_name])
	if dropped_at and mode == "skip":
		_fly_on(dropped_at)


# Flies on past [param planet], just dropped off at, to the nearest planet someone on board
# goes to, when nobody else gets off there and nothing else wants the bus to stop.
func _fly_on(planet: Planet) -> void:
	var stops := _bus.get_route_stops()
	if stops.is_empty() or stops[-1].planet != planet:
		return
	var quest := _giver.get_quest()
	if quest and quest.get_planet() == planet and quest.goal and quest.goal.is_active():
		return
	var tour := _giver.get_tour()
	if tour and tour.passenger.origin == planet and not (tour.goal as VipTourGoal).boarded:
		return
	var next: Planet
	var nearest := INF
	var from := _bus.global_position
	for passenger: Passenger in _cabin.get_passengers():
		var to := passenger.destination
		if to == planet:
			return
		if not to:
			continue
		var distance := from.distance_to(to.get_body_global_position())
		if distance < nearest:
			next = to
			nearest = distance
	if not next:
		return
	skipped_stops += 1
	news.append("Flew on past %s to %s" % [planet.display_name, next.display_name])
	_detour.plot(next)


# Whether the legs from [param from] by [param at] to [param to] keep clear of the hot zone
# and the rocks.
func _is_clear(from: Vector3, at: Vector3, to: Vector3) -> bool:
	var temperature := _bus.temperature
	var star := RouteStop.flat(
		(_star_map.get_current().get_node(^"Star") as Node3D).global_position
	)
	var clear := temperature.hot_zone_radius + Detour.HOT_ZONE_MARGIN
	for leg: Array in [[from, at], [at, to]]:
		var a: Vector3 = leg[0] - star
		var b: Vector3 = leg[1] - star
		if Detour.around(a, b, clear, temperature.zone_radius) != null:
			return false
	for field: Node in _star_map.get_current().find_children("*", "AsteroidField", true, false):
		var rocks := field as AsteroidField
		if Detour._hits_rocks(rocks, from, at) or Detour._hits_rocks(rocks, at, to):
			return false
	return true


func _on_collected() -> void:
	capsules += 1
	news.append("Collected a capsule")
	_collecting = true
	(func() -> void: _collecting = false).call_deferred()
