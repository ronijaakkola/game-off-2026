class_name HoldCue
extends Node2D
## Shows that what a guide card points at is held down, not clicked: a second pointer, the
## game's own dart, fades in beside the control's free end, glides onto it, goes to its
## pressed shape and holds while a ring closes round its tip, then lets go and fades out,
## over and over, until [method stop]; [method play] starts it again. It sits on the
## control's left end, clear of a centred label. Under Reduce motion it holds still,
## pressed, with the ring closed.
## It draws in the viewport's pixels whatever the card's own position and scale, over the
## card's target. The card fades it with its own fade.

## Pixels from the control's left edge to the dart's tip, which sits at the control's
## half height.
const INSET := 13.0
## Where the dart's tip is in its picture, in pixels.
const TIP := Vector2(9.0, 8.0)
## How opaque the dart is, so it reads as a showing, not the player's own pointer.
const ALPHA := 0.85
## How far from its place the dart starts, in pixels.
const GLIDE := Vector2(14.0, 18.0)
## Seconds before the first showing, so the card is in first.
const START_SECONDS := 0.4
## Seconds it takes to fade in or out, to glide into place, it rests there before the
## press, the hold lasts, it rests after letting go, and it is gone before the next.
const FADE_SECONDS := 0.25
const GLIDE_SECONDS := 0.55
const REST_SECONDS := 0.15
const HOLD_SECONDS := 1.2
const LET_GO_SECONDS := 0.2
const GONE_SECONDS := 0.45
## The ring round the tip: its radius and its line, in pixels, and its colours.
const RING_RADIUS := 9.0
const RING_LINE := 2.0
const RING_COLOR := Color(0.957, 0.945, 1, 1)
const TRACK_COLOR := Color(1, 1, 1, 0.2)
## The pointer's two pictures, its own copies: the pointer's are pixels at one size, as a
## system cursor takes, and blur in a big window.
const DART := preload("res://ui/guide_card/icons/dart.svg")
const DART_PRESSED := preload("res://ui/guide_card/icons/dart_pressed.svg")

## What is held, in the viewport's pixels. Its owner updates it as the control moves.
var target_rect := Rect2()

var _playing := false
# 0 hidden, 1 in: fades it out as it stops.
var _alpha := 0.0
# Seconds since it started; below 0 before the first showing.
var _time := 0.0


func _ready() -> void:
	set_process(false)
	hide()


## Starts showing the hold on [member target_rect], after a beat.
func play() -> void:
	_playing = true
	_time = -START_SECONDS
	_alpha = 1.0
	show()
	set_process(true)


## Fades it out.
func stop() -> void:
	_playing = false


func _process(delta: float) -> void:
	_time += delta
	if not _playing:
		_alpha = move_toward(_alpha, 0.0, delta / FADE_SECONDS)
		if _alpha <= 0.0:
			hide()
			set_process(false)
	queue_redraw()


func _draw() -> void:
	if _time < 0.0:
		return
	draw_set_transform_matrix(get_global_transform().affine_inverse())
	var tip := Vector2(target_rect.position.x + INSET, target_rect.get_center().y).round()
	if Settings.reduce_motion:
		_draw_cue(tip, true, 1.0, _alpha)
		return
	var press_at := GLIDE_SECONDS + REST_SECONDS
	var let_go_at := press_at + HOLD_SECONDS
	var out_at := let_go_at + LET_GO_SECONDS
	var at := fmod(_time, out_at + FADE_SECONDS + GONE_SECONDS)
	var fade := minf(at / FADE_SECONDS, 1.0 - (at - out_at) / FADE_SECONDS)
	var glide := 1.0 - _ease_out(at / GLIDE_SECONDS)
	var held := at >= press_at and at < let_go_at
	var closed := clampf((at - press_at) / HOLD_SECONDS, 0.0, 1.0)
	_draw_cue(tip + GLIDE * glide, held, closed, _alpha * clampf(fade, 0.0, 1.0))


# The ring, [param closed] of the way round from the top, under the dart, its tip at
# [param tip]. Before the press there is no ring.
func _draw_cue(tip: Vector2, held: bool, closed: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	if closed > 0.0:
		var track := Color(TRACK_COLOR, TRACK_COLOR.a * alpha)
		draw_arc(tip, RING_RADIUS, 0.0, TAU, 48, track, RING_LINE, true)
		var from := -PI * 0.5
		var color := Color(RING_COLOR, alpha)
		draw_arc(tip, RING_RADIUS, from, from + TAU * closed, 48, color, RING_LINE, true)
	var dart := DART_PRESSED if held else DART
	draw_texture(dart, tip - TIP, Color(1, 1, 1, ALPHA * alpha))


static func _ease_out(t: float) -> float:
	var left := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - left * left * left
