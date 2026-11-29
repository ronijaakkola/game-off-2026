class_name ShieldKey
extends BusKey
## The Shield key in the bus bar, a small [BusKey]. The bus status sets what it shows: while
## the shield is up the key stays down, the shield's pale blue filling the cap by
## [member up_share], the time it has left; while it cools down the key is off and a faint
## fill grows back by [member recharge] until it is ready again.

const UP_COLOR := Color(0.62, 0.86, 1.0, 0.6)
const RECHARGE_COLOR := Color(0.62, 0.86, 1.0, 0.18)

## The share of the shield's time up that is left, from 0 to 1. Above 0 the key latches down.
var up_share := 0.0:
	set(value):
		if not is_equal_approx(value, up_share):
			up_share = value
			queue_redraw()
## How far the shield has cooled down, from 0 as it drops to 1 ready.
var recharge := 1.0:
	set(value):
		if not is_equal_approx(value, recharge):
			recharge = value
			queue_redraw()


func _draw() -> void:
	var face := _draw_cap()
	if up_share > 0.0:
		RoundedFill.draw(self, face, CAP_RADIUS, up_share, UP_COLOR)
	elif recharge < 1.0:
		RoundedFill.draw(self, face, CAP_RADIUS, recharge, RECHARGE_COLOR)
	if symbol:
		var at := face.position + ((face.size - Vector2.ONE * SYMBOL_SIZE) / 2.0).floor()
		var ink := Color(SYMBOL_COLOR, 0.4) if disabled and up_share <= 0.0 else SYMBOL_COLOR
		draw_texture_rect(symbol, Rect2(at, Vector2.ONE * SYMBOL_SIZE), false, ink)


func _is_down() -> bool:
	return is_pressed() or up_share > 0.0
