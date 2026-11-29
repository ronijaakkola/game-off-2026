class_name GaugeAlarm
extends RefCounted
## The warning a bus bar gauge shows round itself: a frame, a faint fill with a 1 px border,
## and once every [constant WAVE_SECONDS] a flash of the frame and a ring bursting out of
## it, fading as it spreads. Reduce motion keeps the frame and drops the flash and the
## rings. Its gauge calls [method advance] every frame while it warns, and [method draw]
## from its own [method CanvasItem._draw].

const WAVE_SECONDS := 1.2
# How far the frame reaches past the gauge on each side. Below, the gauge says how far,
# since its own bottom margin leaves room under its bar.
const FRAME_SIDE := 6.0
const FRAME_TOP := 5.0
const FRAME_RADIUS := 6
# The frame's fill and border opacity at rest, and at the flash as a ring leaves.
const FRAME_FILL := 0.08
const FRAME_FILL_FLASH := 0.24
const FRAME_BORDER := 0.45
const FRAME_BORDER_FLASH := 0.9
# A ring spreads this far out of the frame, in this long, starting at this opacity.
const WAVE_REACH := 14.0
const WAVE_LIFE := 0.9
const WAVE_ALPHA := 0.85
const WAVE_WIDTH := 2

## The frame's and the rings' colour.
var color := Color.WHITE

var _bottom := 0.0
var _frame := StyleBoxFlat.new()
var _wave := StyleBoxFlat.new()
# Seconds since the warning started, which times the rings.
var _time := 0.0


## [param bottom] is how far the frame reaches below the gauge, negative to tuck it in.
func _init(bottom: float) -> void:
	_bottom = bottom
	_frame.set_border_width_all(1)
	_frame.set_corner_radius_all(FRAME_RADIUS)
	_wave.draw_center = false
	_wave.set_border_width_all(WAVE_WIDTH)


## Starts the rings over, so the first leaves as the warning shows.
func restart() -> void:
	_time = 0.0


func advance(delta: float) -> void:
	_time += delta


## The flash as a ring leaves, from 1 fading to 0 as it spreads.
func get_flash() -> float:
	var age := _wave_age()
	return 0.0 if age >= 1.0 else (1.0 - age) * (1.0 - age)


## Draws the frame round a gauge of [param size] on [param item], and the newest ring.
func draw(item: CanvasItem, size: Vector2) -> void:
	var flash := get_flash()
	var frame := Rect2(Vector2.ZERO, size).grow_individual(
		FRAME_SIDE, FRAME_TOP, FRAME_SIDE, _bottom
	)
	_frame.bg_color = Color(color, lerpf(FRAME_FILL, FRAME_FILL_FLASH, flash))
	_frame.border_color = Color(color, lerpf(FRAME_BORDER, FRAME_BORDER_FLASH, flash))
	item.draw_style_box(_frame, frame)
	var age := _wave_age()
	if age >= 1.0:
		return
	var spread := ease(age, 0.4) * WAVE_REACH
	_wave.border_color = Color(color, WAVE_ALPHA * (1.0 - age) * (1.0 - age))
	_wave.set_corner_radius_all(FRAME_RADIUS + roundi(spread))
	item.draw_style_box(_wave, frame.grow(spread))


# How far the newest ring has spread, from 0 as it leaves the frame to 1 once it has gone.
# Reduce motion sends none.
func _wave_age() -> float:
	if Settings.reduce_motion:
		return 1.0
	return fmod(_time, WAVE_SECONDS) / WAVE_LIFE
