class_name PromotionMark
extends Control
## What marks a transmission as the promotion: a faint glow in the bus's yellow falling from
## the modal's top edge, under what the modal shows, and [member tag] beside the caller's
## name. It sits in the modal's panel, which lays it out inside its padding, and draws the
## glow out over that padding to the panel's edges.
## The glow blooms in as the caller's picture comes up, past its resting reach and strength
## and back, and the tag pops in just after. Under Reduce motion both only fade in.

const COLOR := Color(0.961, 0.78, 0.29)
## How strong the glow is at the top edge at rest, and how far down it reaches, in pixels.
const REST_ALPHA := 0.14
const REST_REACH := 52.0
## How far it reaches at the peak of its bloom, and how many times its resting strength.
const BLOOM_REACH := 76.0
const BLOOM_STRENGTH := 2.0
## Seconds the glow takes to fall to its peak, and then to settle back to rest.
const BLOOM_SECONDS := 0.2
const SETTLE_SECONDS := 0.7
## Seconds after the glow starts before the tag pops in, how long that takes, and how small
## the tag starts.
const TAG_DELAY := 0.1
const TAG_SECONDS := 0.25
const TAG_START_SCALE := 0.9
## Seconds both take to fade in under Reduce motion.
const STILL_SECONDS := 0.2
## The panel's corner radius and border, which the glow stays inside.
const CORNER := 12.0
const BORDER := 1.0
## How many straight pieces draw each rounded corner.
const CORNER_STEPS := 6

## The "Promotion" tag beside the caller's name.
@export var tag: Control

## How far down the glow reaches, in pixels, and how strong it is as a share of
## [constant REST_ALPHA].
var reach := 0.0:
	set(value):
		reach = value
		queue_redraw()
var strength := 0.0:
	set(value):
		strength = value
		queue_redraw()

var _motion: Tween


## Hides the glow and the tag, as for a transmission that is no promotion.
func clear() -> void:
	if _motion:
		_motion.kill()
	strength = 0.0
	tag.hide()


## The glow blooms in and the tag pops in after it, [param delay] seconds from now.
func come_in(delay: float) -> void:
	clear()
	tag.show()
	tag.modulate.a = 0.0
	_motion = create_tween().set_parallel()
	if Settings.reduce_motion:
		reach = REST_REACH
		_motion.tween_property(self, "strength", 1.0, STILL_SECONDS).set_delay(delay)
		_motion.tween_property(tag, "modulate:a", 1.0, STILL_SECONDS).set_delay(delay)
		return
	reach = 0.0
	tag.pivot_offset = tag.size * 0.5
	tag.scale = Vector2.ONE * TAG_START_SCALE
	for step: Array in [["reach", BLOOM_REACH, REST_REACH], ["strength", BLOOM_STRENGTH, 1.0]]:
		var path: String = step[0]
		(
			_motion
			. tween_property(self, path, step[1], BLOOM_SECONDS)
			. set_delay(delay)
			. set_ease(Tween.EASE_OUT)
			. set_trans(Tween.TRANS_EXPO)
		)
		(
			_motion
			. tween_property(self, path, step[2], SETTLE_SECONDS)
			. set_delay(delay + BLOOM_SECONDS)
			. set_ease(Tween.EASE_IN_OUT)
			. set_trans(Tween.TRANS_SINE)
		)
	var tag_delay := delay + TAG_DELAY
	for path: String in ["modulate:a", "scale"]:
		var end: Variant = 1.0 if path == "modulate:a" else Vector2.ONE
		(
			_motion
			. tween_property(tag, path, end, TAG_SECONDS)
			. set_delay(tag_delay)
			. set_ease(Tween.EASE_OUT)
			. set_trans(Tween.TRANS_CUBIC)
		)


## Shows both at rest at once, as when the player skips ahead. Nothing while they are
## cleared.
func settle() -> void:
	if not tag.visible:
		return
	if _motion:
		_motion.kill()
	reach = REST_REACH
	strength = 1.0
	tag.modulate.a = 1.0
	tag.scale = Vector2.ONE


# The glow: the panel's top, rounded as its corners are, in yellow that fades to nothing
# [member reach] pixels down. The panel put this control inside its padding, the same on
# both sides, so its own position is how far out the panel's edges are.
func _draw() -> void:
	if strength <= 0.0 or reach <= 0.0:
		return
	# Never shorter than the corners, so the shape stays one the engine can fill.
	var depth := maxf(reach, CORNER)
	var left := BORDER - position.x
	var top := BORDER - position.y
	var right := size.x + position.x - BORDER
	var radius := CORNER - BORDER
	var points := PackedVector2Array()
	for i: int in CORNER_STEPS + 1:
		var angle := PI + (PI / 2.0) * i / CORNER_STEPS
		points.append(Vector2(left + radius, top + radius) + Vector2.from_angle(angle) * radius)
	for i: int in CORNER_STEPS + 1:
		var angle := -PI / 2.0 + (PI / 2.0) * i / CORNER_STEPS
		points.append(Vector2(right - radius, top + radius) + Vector2.from_angle(angle) * radius)
	points.append(Vector2(right, top + depth))
	points.append(Vector2(left, top + depth))
	var colors := PackedColorArray()
	for point: Vector2 in points:
		var fade := 1.0 - clampf((point.y - top) / depth, 0.0, 1.0)
		colors.append(Color(COLOR, REST_ALPHA * strength * fade))
	draw_polygon(points, colors)
