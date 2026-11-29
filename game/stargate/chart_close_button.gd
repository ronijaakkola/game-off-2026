class_name ChartCloseButton
extends MarginContainer
## Closes the star chart opened to travel: an ✕ on the glass in the HUD's bottom right
## corner, the pause button's twin across the bus bars. [StarTravel] shows it and listens.

## The player pressed it.
signal pressed


func _ready() -> void:
	(%Button as Button).pressed.connect(pressed.emit)
