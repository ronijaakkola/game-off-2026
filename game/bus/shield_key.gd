class_name ShieldKey
extends BusKey
## The Shield key in the bus bar, a small [BusKey] with a lamp under its symbol, that
## toggles the shield. The bus status sets what it shows: while the shield is [member up]
## the key stays down and the lamp is lit in the shield's pale blue; disabled, as with the
## tank empty, the cap and the symbol are dim.

const LAMP_SIZE := Vector2(10.0, 3.0)
const LAMP_GAP := 3.0
const LAMP_COLOR := Color(0.62, 0.86, 1.0)
const LAMP_OFF_COLOR := Color(0.0, 0.0, 0.0, 0.4)

## Whether the shield is up, which latches the key down and lights the lamp.
var up := false:
	set(value):
		if value != up:
			up = value
			queue_redraw()

var _lamp := StyleBoxFlat.new()


func _ready() -> void:
	super()
	_lamp.set_corner_radius_all(2)


func _draw() -> void:
	var face := _draw_cap()
	# The symbol stays centred on the cap, level with the other keys', and the lamp sits
	# under it.
	var top := face.position.y + floorf((face.size.y - SYMBOL_SIZE) / 2.0)
	if symbol:
		var at := Vector2(face.position.x + floorf((face.size.x - SYMBOL_SIZE) / 2.0), top)
		var ink := Color(SYMBOL_COLOR, 0.4) if disabled and not up else SYMBOL_COLOR
		draw_texture_rect(symbol, Rect2(at, Vector2.ONE * SYMBOL_SIZE), false, ink)
	var lamp_at := Vector2(
		face.position.x + floorf((face.size.x - LAMP_SIZE.x) / 2.0), top + SYMBOL_SIZE + LAMP_GAP
	)
	_lamp.bg_color = LAMP_COLOR if up else LAMP_OFF_COLOR
	_lamp.draw(get_canvas_item(), Rect2(lamp_at, LAMP_SIZE))


func _is_down() -> bool:
	return is_pressed() or up
