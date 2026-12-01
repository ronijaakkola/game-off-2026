class_name ResearchDot
extends Control
## The dot on the upper right corner of the dock panel's research tile while its button
## nudges ([ResearchNudge], which shows it and sets how bright it is): the Frameshift key's
## yellow, cut out of the tile by a gap in the panel's colour. It pops in and shrinks out,
## and only fades under Reduce motion.

const COLOR := Color(0.961, 0.78, 0.29)
const GAP_COLOR := Color(0.125, 0.105, 0.275)
const RADIUS := 3.5
const GAP := 1.5
## Its opacity at its dimmest.
const DIM := 0.3
## It grows in from this size with a slight overshoot, and shrinks out to [constant OUT_SCALE].
const IN_SCALE := 0.4
const IN_SECONDS := 0.35
const OUT_SCALE := 0.6
const OUT_SECONDS := 0.15
const FADE_SECONDS := 0.15

## Whether the dot shows. A change animates from where the dot is.
var showing := false:
	set(value):
		if value == showing:
			return
		showing = value
		_animate()

## How bright the dot is, from 0 at its dimmest to 1.
var strength := 1.0:
	set(value):
		strength = value
		queue_redraw()

# A rounded box drawn as a disc, so its edge is as crisp as the tile's.
var _disc := StyleBoxFlat.new()
var _pop: Tween


func _ready() -> void:
	_disc.set_corner_radius_all(ceili(RADIUS + GAP))
	pivot_offset = size / 2.0
	visible = false
	modulate.a = 0.0


func _animate() -> void:
	if _pop:
		_pop.kill()
	_pop = create_tween().set_parallel()
	var still := Settings.reduce_motion
	if showing:
		if not visible and not still:
			scale = Vector2.ONE * IN_SCALE
		visible = true
		_pop.tween_property(self, ^"modulate:a", 1.0, FADE_SECONDS)
		(
			_pop
			. tween_property(self, ^"scale", Vector2.ONE, 0.0 if still else IN_SECONDS)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
	else:
		_pop.tween_property(self, ^"modulate:a", 0.0, OUT_SECONDS).set_ease(Tween.EASE_OUT)
		if not still:
			(
				_pop
				. tween_property(self, ^"scale", Vector2.ONE * OUT_SCALE, OUT_SECONDS)
				. set_trans(Tween.TRANS_CUBIC)
				. set_ease(Tween.EASE_OUT)
			)
		_pop.chain().tween_callback(hide)


func _draw() -> void:
	_disc.bg_color = GAP_COLOR
	draw_style_box(_disc, Rect2(Vector2.ZERO, size))
	_disc.bg_color = Color(COLOR, lerpf(DIM, 1.0, strength))
	draw_style_box(_disc, Rect2(Vector2.ZERO, size).grow(-GAP))
