class_name ChoicePlate
extends MarginContainer
## One of the last choice's two sides on the end screen, with the share of players who made
## it: a quiet slanted plate that fills from its left edge as far as that share, never
## narrower than a sliver, so a 0 % still reads as a plate. The player's own choice is
## lighter and tagged "Your choice"; the other is dim. Without a share there is no fill, and
## a dash or nothing stands for the number.

## Seconds the fill takes to reach its share, easing out hard, so most of it is there at once
## and the last of it settles.
const FILL_SECONDS := 0.7
## The narrowest the fill gets, in pixels.
const SLIVER := 10.0
const PLATE_COLOR := Color(1.0, 1.0, 1.0, 0.1)
const OWN_FILL_COLOR := Color(1.0, 1.0, 1.0, 0.34)
const OTHER_FILL_COLOR := Color(1.0, 1.0, 1.0, 0.14)
## How the other choice's words fade.
const OTHER_ALPHA := 0.65

# Below 0 while there is no share to show.
var _share := -1.0
var _mine := false
# How far the fill has come toward its share, 0 to 1.
var _reach := 1.0
var _fill: Tween
var _plate := _slanted(PLATE_COLOR)


## Shows [param what] the choice was, tagged as the player's own when [param mine], with no
## share yet: a dash for the number when [param dash], else nothing.
func show_choice(what: String, mine: bool, dash: bool) -> void:
	_share = -1.0
	_mine = mine
	(%What as Label).text = what
	(%Percent as Label).text = "—"
	(%Percent as Control).visible = dash
	# A dash is dim even on the player's own plate: it stands for a number that isn't there.
	(%Percent as Control).modulate.a = OTHER_ALPHA if mine else 1.0
	(%Tag as Control).visible = mine
	(%Content as Control).modulate.a = 1.0 if mine else OTHER_ALPHA
	_set_reach(1.0)


## Shows the [param share] of players, 0 to 1, who made this choice. The fill shows whole
## until [method fill].
func show_share(share: float) -> void:
	_share = clampf(share, 0.0, 1.0)
	(%Percent as Label).text = "%d%%" % roundi(_share * 100.0)
	(%Percent as Control).visible = true
	(%Percent as Control).modulate.a = 1.0
	_set_reach(1.0)


## Fills the plate from a sliver to its share, starting [param delay] seconds from now. Under
## Reduce motion it shows whole at once. Without a share it does nothing.
func fill(delay: float) -> void:
	if _share < 0.0:
		return
	if _fill:
		_fill.kill()
	if Settings.reduce_motion:
		_set_reach(1.0)
		return
	_set_reach(0.0)
	_fill = create_tween()
	(
		_fill
		. tween_method(_set_reach, 0.0, 1.0, FILL_SECONDS)
		. set_delay(delay)
		. set_ease(Tween.EASE_OUT)
		. set_trans(Tween.TRANS_EXPO)
	)


func _draw() -> void:
	draw_style_box(_plate, Rect2(Vector2.ZERO, size))
	if _share < 0.0:
		return
	# The plate's lean takes its height times the skew off what the share can fill, so a full
	# share reaches the plate's right edge and an empty one stops at its left.
	var lean := size.y * _plate.skew.x
	var width := maxf(SLIVER, lean + _share * _reach * (size.x - lean))
	var fill_box := _slanted(OWN_FILL_COLOR if _mine else OTHER_FILL_COLOR)
	draw_style_box(fill_box, Rect2(0.0, 0.0, width, size.y))


func _set_reach(reach: float) -> void:
	_reach = reach
	queue_redraw()


# A plate of [param color] leaning as the slanted buttons do.
static func _slanted(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.skew = Vector2(0.176, 0.0)
	box.set_corner_radius_all(3)
	return box
