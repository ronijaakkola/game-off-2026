class_name StarGoal
extends Goal
## A goal to get the bus to another star system: done once it docks at a planet there. A
## milestone.

var system: StarSystem
var _text: String


func _init(text: String, to: StarSystem) -> void:
	_text = text
	system = to


func get_text() -> String:
	return _text


func _on_bus_docked(at: Planet) -> void:
	if system.has_planet(at):
		_complete()
