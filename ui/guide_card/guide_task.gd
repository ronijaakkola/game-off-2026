class_name GuideTask
extends HBoxContainer
## One thing a [GuideCard] asks the player to try: a ring, and beside it what to do, with
## control icons in its text ([ControlIcons]). Once [member done], the ring is a disc with
## a tick, the text dims and a line goes through each of its lines, as a met goal's row
## has. As it is ticked, the disc grows into place from [constant POP_SCALE], overshooting
## a little, while the text dims and the lines draw from the left; at once under Reduce
## motion.

## The ring's size, and the room between it and the text, in pixels.
const TICK_SIZE := 16.0
const GAP := 8
## How wide the text is, in pixels: what a card's text has, less the ring.
const TEXT_WIDTH := 232.0 - TICK_SIZE - GAP
## Pixels the ring sits below the row's top, so its middle is the first line's.
const TICK_DROP := 0
const RING := Color(0.957, 0.945, 1, 0.4)
const DISC := Color(0.957, 0.945, 1)
const INK := Color(0.106, 0.09, 0.251)
## How much of the text shows once it is done.
const DONE_ALPHA := 0.65
## The disc's size as it is ticked, as a share of its own, and the seconds it takes to
## grow into place.
const POP_SCALE := 0.7
const POP_SECONDS := 0.3
## Seconds the text takes to dim and the lines to draw.
const STRIKE_SECONDS := 0.2

var done := false:
	set(value):
		if done == value:
			return
		done = value
		if _motion:
			_motion.kill()
		if not done or Settings.reduce_motion or not is_inside_tree():
			_set_pop(1.0)
			_set_struck(1.0 if done else 0.0)
			return
		_motion = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
		_motion.tween_method(_set_pop, POP_SCALE, 1.0, POP_SECONDS).set_trans(Tween.TRANS_BACK)
		_motion.tween_method(_set_struck, 0.0, 1.0, STRIKE_SECONDS).set_trans(Tween.TRANS_QUART)

var _tick := Control.new()
var _label := RichTextLabel.new()
# Draws the lines through the text. A child of the label, so it lies over it.
var _strike := Control.new()
# The ring's scale, and how far the text has dimmed and its lines are drawn, 0 to 1.
var _pop := 1.0
var _struck := 0.0
var _motion: Tween


func _init(text: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", GAP)
	var drop := MarginContainer.new()
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	drop.add_theme_constant_override(&"margin_top", TICK_DROP)
	add_child(drop)
	_tick.custom_minimum_size = Vector2.ONE * TICK_SIZE
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.draw.connect(_draw_tick)
	drop.add_child(_tick)
	_label.theme_type_variation = &"TooltipSentenceRichTextLabel"
	_label.custom_minimum_size.x = TEXT_WIDTH
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ControlIcons.write(_label, text)
	add_child(_label)
	_strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strike.draw.connect(_draw_strike)
	_label.add_child(_strike)
	_label.resized.connect(_strike.queue_redraw)


func _set_pop(value: float) -> void:
	_pop = value
	_tick.queue_redraw()


func _set_struck(value: float) -> void:
	_struck = value
	_label.modulate.a = lerpf(1.0, DONE_ALPHA, value)
	_strike.queue_redraw()


func _draw_tick() -> void:
	var centre := Vector2.ONE * TICK_SIZE * 0.5
	_tick.draw_set_transform(centre * (1.0 - _pop), 0.0, Vector2.ONE * _pop)
	if not done:
		_tick.draw_circle(centre, TICK_SIZE * 0.5 - 0.75, RING, false, 1.5, true)
		return
	_tick.draw_circle(centre, TICK_SIZE * 0.5, DISC, true, -1.0, true)
	var tick := PackedVector2Array([Vector2(4.75, 8.25), Vector2(7.0, 10.5), Vector2(11.25, 5.75)])
	_tick.draw_polyline(tick, INK, 1.5, true)


# A 1 px line through the middle of each line of the text, as wide as that line once
# drawn.
func _draw_strike() -> void:
	if _struck <= 0.0:
		return
	for line: int in _label.get_line_count():
		var middle := _label.get_line_offset(line) + _label.get_line_height(line) * 0.5
		var y := roundf(middle) + 0.5
		var end := _label.get_line_width(line) * _struck
		_strike.draw_line(Vector2(0.0, y), Vector2(end, y), DISC, 1.0)
