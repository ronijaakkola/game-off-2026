class_name SpotGoal
extends Goal
## A goal to get the bus to a place in open space: done the moment it is within
## [member radius] of [member spot] on the orbit plane, flying or not. A milestone.

## Where to get to, in global space, and how near counts, in units.
var spot: Vector3
var radius: float
var _text: String


func _init(text: String, at: Vector3, near: float) -> void:
	_text = text
	spot = at
	radius = near


func get_text() -> String:
	return _text


func _on_bus_moved(position: Vector3, _on_board: Array[Passenger], _in_flight: bool) -> void:
	if RouteStop.flat(position - spot).length() <= radius:
		_complete()
