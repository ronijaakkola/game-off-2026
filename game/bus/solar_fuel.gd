class_name SolarFuel
extends Node
## The Solar fuel upgrade ([constant BusTraits.Type.SOLAR_FUEL]): while the bus flies in a
## star's heat zone, the star fills its tank, free, by [constant EDGE_RATE] a second at the
## zone's edge, rising to [constant HOT_RATE] at the hot zone's edge and holding there
## inside it. It goes by the zone as it is now, so a swell reaches further. Only flying
## fills it, as only flying burns it, and never during a tow, whose tank is filled at the
## end, or while the [member heat_zone] holds. A black hole has no light to give.

## Fuel a second the star gives at the heat zone's edge, and at the hot zone's edge and
## inside it. Flying at a bare bus's top speed burns 3 a second, so the hot zone fills the
## tank faster than flying empties it.
const EDGE_RATE := 2.0
const HOT_RATE := 6.0

## The bus whose tank it fills.
@export var bus: FrameshiftBus
## Says which system's star the bus is near.
@export var star_map: StarMap
## While it holds, as while the star chart is open, the star gives nothing.
@export var heat_zone: HeatZone


func _process(delta: float) -> void:
	if bus == null or star_map == null:
		return
	if not bus.get_stats().get_traits().has(BusTraits.Type.SOLAR_FUEL):
		return
	if bus.state != FrameshiftBus.State.FLYING or bus.is_towing():
		return
	if heat_zone and heat_zone.held:
		return
	var rate := get_rate()
	if rate > 0.0:
		bus.get_fuel_tank().refuel(rate * delta)


## Fuel a second the star would give the bus where it is now, flying or not.
func get_rate() -> float:
	var system := star_map.get_nearest_system(bus.global_position)
	if system.scrambles_gauges:
		return 0.0
	var zone := system.get_zone_radius()
	var distance := RouteStop.flat(bus.global_position - system.global_position).length()
	if zone <= 0.0 or distance >= zone:
		return 0.0
	var hot := system.get_hot_zone_radius()
	var into := clampf(inverse_lerp(zone, hot, distance), 0.0, 1.0) if zone > hot else 1.0
	return lerpf(EDGE_RATE, HOT_RATE, into)
