class_name ChartCloseButton
extends MarginContainer
## Closes the star chart opened to travel, back into the system the bus is in: "Back to"
## and that star's name on the glass in the HUD's bottom right corner, across the bus bars
## from the pause button. [StarTravel] shows it and listens.

## The player pressed it.
signal pressed


func _ready() -> void:
	(%Button as Button).pressed.connect(pressed.emit)


## Names [param system] as the star it goes back to.
func show_star(system: StarSystem) -> void:
	(%Button as Button).text = "Back to %s" % system.display_name
