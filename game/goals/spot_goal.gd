class_name SpotGoal
extends Goal
## A goal to get the bus to a place in open space: done the moment it is within
## [member radius] of [member spot] on the orbit plane, flying or not, under its own power:
## a tow pulling [member bus] through it counts for nothing. A milestone.

## Where to get to, in global space, and how near counts, in units.
var spot: Vector3
var radius: float
## The bus, whose tow through the spot doesn't count. None, and anything does.
var bus: FrameshiftBus
var _text: String


func _init(text: String, at: Vector3, near: float, towed: FrameshiftBus = null) -> void:
	_text = text
	spot = at
	radius = near
	bus = towed


func get_text() -> String:
	return _text


func _on_bus_moved(position: Vector3, _on_board: Array[Passenger], _in_flight: bool) -> void:
	if bus and bus.is_towing():
		return
	if RouteStop.flat(position - spot).length() <= radius:
		_complete()
