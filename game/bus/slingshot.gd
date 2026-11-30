class_name Slingshot
extends Node
## The Slingshot upgrade ([constant BusTraits.Type.SLINGSHOT]): while the bus flies within a
## planet's pull ([constant PULL] off its surface), leaving one or nearing one as much as
## passing it, its top speed is [constant BOOST] percent higher, and once it is clear the
## boost fades back over [constant FADE_SECONDS]. It is a modifier on the bus's MAX_SPEED
## stat, so the heat zone's and the asteroid field's caps still hold, a tow still goes at
## its own pace and fuel still burns by the distance flown.

## How far off a planet's surface its pull reaches, in units.
const PULL := 1.5
## How much faster the bus may fly in a pull, in percent of its top speed.
const BOOST := 40.0
## Seconds the boost takes to fade once the bus is out of every pull.
const FADE_SECONDS := 4.0

## The bus it speeds up.
@export var bus: FrameshiftBus
## Where the planets that pull it are.
@export var star_map: StarMap

var _modifier := StatModifier.new(BusStats.Type.MAX_SPEED, StatModifier.Kind.PERCENT)
var _applied := false
# Seconds since the bus last flew in a pull.
var _since_pull := INF


func _process(delta: float) -> void:
	if bus == null or star_map == null:
		return
	var fitted := bus.get_stats().get_traits().has(BusTraits.Type.SLINGSHOT)
	if fitted and bus.state == FrameshiftBus.State.FLYING and is_in_pull():
		_since_pull = 0.0
	else:
		_since_pull += delta
	var share := clampf(1.0 - _since_pull / FADE_SECONDS, 0.0, 1.0) if fitted else 0.0
	_apply(roundf(BOOST * share))


## Whether the bus is within [constant PULL] of a planet's surface.
func is_in_pull() -> bool:
	for planet: Planet in star_map.get_active_planets():
		var at := planet.get_body_global_position()
		var gap := RouteStop.flat(at - bus.global_position).length()
		if gap <= planet.radius + PULL:
			return true
	return false


## The boost on the bus's top speed now, in percent.
func get_boost() -> float:
	return _modifier.amount if _applied else 0.0


# Sets the boost to [param amount] percent, in whole percents so the stat changes only as
# often as it shows.
func _apply(amount: float) -> void:
	if amount == get_boost():
		return
	var stats := bus.get_stats()
	if _applied:
		stats.remove_modifier(_modifier)
		_applied = false
	if amount > 0.0:
		_modifier.amount = amount
		stats.add_modifier(_modifier)
		_applied = true
