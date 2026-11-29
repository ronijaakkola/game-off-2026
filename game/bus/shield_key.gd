class_name ShieldKey
extends BusKey
## The Shield key in the bus bar, a small [BusKey] that toggles the shield. The bus status
## sets what it shows: while the shield is up ([member up]) the key stays down, the shield's
## pale blue filling the cap.

const UP_COLOR := Color(0.62, 0.86, 1.0, 0.6)

## Whether the shield is up. While it is, the key latches down.
var up := false:
	set(value):
		if value != up:
			up = value
			queue_redraw()


func _draw() -> void:
	var face := _draw_cap()
	if up:
		RoundedFill.draw(self, face, CAP_RADIUS, 1.0, UP_COLOR)
	if symbol:
		var at := face.position + ((face.size - Vector2.ONE * SYMBOL_SIZE) / 2.0).floor()
		var ink := Color(SYMBOL_COLOR, 0.4) if disabled and not up else SYMBOL_COLOR
		draw_texture_rect(symbol, Rect2(at, Vector2.ONE * SYMBOL_SIZE), false, ink)


func _is_down() -> bool:
	return is_pressed() or up
