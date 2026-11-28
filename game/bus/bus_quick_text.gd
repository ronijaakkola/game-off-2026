class_name BusQuickText
extends Control
## A stamp of a few words with an icon that lands just above the bus when something about
## the player's driving is worth a nod, then goes after 1.5 s. Any system given it calls
## [method show_text]. It keeps its size on screen at any zoom, follows the bus while it
## shows, and hides while a planet's or the bus's panel is open, dropping any text then.
## One shows at a time: a new text takes the place of the one showing. A stamp
## ([method stamp]) is a quicker one at a new angle each time, and several at once land one
## after another. It says [constant RESERVE_TEXT] itself when the bus's Reserve tank opens.

## What the text says about the driving, which picks its colour.
enum Kind { REMARK = 0, GAIN = 1, LOSS = 2 }

const COLORS: Dictionary[Kind, Color] = {
	## The bus's yellow: worth a nod, neither pays nor costs.
	Kind.REMARK: Color(0.96, 0.78, 0.29),
	## The gain's green: something that paid off.
	Kind.GAIN: Color(0.549, 0.851, 0.4),
	## The loss's red: something that cost.
	Kind.LOSS: Color(0.949, 0.302, 0.4),
}
const OUTLINE_COLOR := Color(0.078, 0.071, 0.188)
const SHADOW_COLOR := Color(0.043, 0.035, 0.125)
const SHADOW_OFFSET := Vector2(1.0, 2.0)
const OUTLINE_PIXELS := 2.0
const FONT_SIZE := 14
const ICON_SIZE := 15.0
const GAP := 3.0
## How tall Baloo 2's capitals are, as a share of the font size, so the icon centres on
## them.
const CAP_HEIGHT := 0.68
## Counter-clockwise, so the text climbs to the right.
const TILT_DEGREES := -5.0
## How far a stamp's tilt strays from [constant TILT_DEGREES] either way, and how much it
## differs at least from the last one's, so one after another reads as a new stamp.
const STAMP_TILT_SPREAD := 6.0
const STAMP_TILT_CHANGE := 3.0
## Seconds a text holds once it has landed, and a stamp's.
const HOLD_SECONDS := 1.05
const STAMP_HOLD_SECONDS := 0.45
## Seconds from one stamp landing to the next, when several come at once.
const STAMP_GAP := 0.3
## The gap between the stamp's lowest point and the top of the bus on screen, in pixels.
const BUS_GAP := 6.0
const FONT := preload("res://ui/fonts/baloo_2.ttf")
const WEIGHT_TAG := 2003265652
const RESERVE_TEXT := "Reserve tank!"
const FUEL_ICON := preload("res://shared/icons/fuel.svg")
const DEBUG_GROUP := "Quick text"
const DEBUG_TEXTS: Dictionary[Kind, String] = {
	Kind.REMARK: "Quick stop!",
	Kind.GAIN: "Straight to the Moon!",
	Kind.LOSS: "Rough stop!",
}
const DEBUG_ICONS: Dictionary[Kind, Texture2D] = {
	Kind.REMARK: preload("res://game/bus/icons/timer.svg"),
	Kind.GAIN: preload("res://shared/icons/circle_check.svg"),
	Kind.LOSS: FUEL_ICON,
}

## The camera the bus is seen through.
@export var camera: Camera3D
@export var bus: FrameshiftBus
## The side panels: while one shows, so do no texts.
@export var panels: Array[SidePanel] = []

## How big the stamp draws, about its centre. The motion animates it.
var stamp_scale := 1.0:
	set(value):
		stamp_scale = value
		queue_redraw()

var _font := FontVariation.new()
var _text := ""
var _icon: Texture2D
var _color := Color.WHITE
var _text_width := 0.0
var _tilt := TILT_DEGREES
var _play: Tween
# When the last stamp starts, in ticks, so the next waits its turn.
var _last_stamp_at := -1000000


func _ready() -> void:
	process_priority = FrameOrder.SCREEN_MARKERS
	_font.base_font = FONT
	_font.variation_opentype = {WEIGHT_TAG: 800}
	hide()
	set_process(false)
	if bus:
		bus.get_fuel_tank().reserve_opened.connect(
			show_text.bind(RESERVE_TEXT, FUEL_ICON, Kind.REMARK)
		)
	DebugPanel.add_button("Remark", _debug_show.bind(Kind.REMARK), self, DEBUG_GROUP)
	DebugPanel.add_button("Gain", _debug_show.bind(Kind.GAIN), self, DEBUG_GROUP)
	DebugPanel.add_button("Loss", _debug_show.bind(Kind.LOSS), self, DEBUG_GROUP)
	DebugPanel.add_button("Three stamps", _debug_stamp, self, DEBUG_GROUP)


func _process(_delta: float) -> void:
	if _is_panel_open():
		_stop()
		return
	var model := bus.get_model()
	var at := model.global_position
	visible = not camera.is_position_behind(at)
	var middle := camera.unproject_position(at)
	var top := camera.unproject_position(at + camera.global_basis.y * FrameshiftBus.RADIUS)
	# The tilted stamp's lowest corner, its outline and shadow included, sits BUS_GAP
	# above the bus.
	var half := _get_half_size()
	var tilt := absf(deg_to_rad(_tilt))
	var drop := half.x * sin(tilt) + half.y * cos(tilt)
	position = Vector2(middle.x, top.y - BUS_GAP - drop)


## Shows [param text] with [param icon], a white Lucide icon, in [param kind]'s colour over
## the bus, in place of any text showing. Dropped while a panel is open.
func show_text(text: String, icon: Texture2D, kind := Kind.REMARK) -> void:
	_tilt = TILT_DEGREES
	_play_text(text, icon, kind, HOLD_SECONDS)


## Shows [param text] as [method show_text] does, but quicker and tilted a little
## differently from the last. One called while another is still landing waits until
## [constant STAMP_GAP] after it, so several at once land one after another. Returns the
## seconds until it lands, so something can land with it.
func stamp(text: String, icon: Texture2D, kind := Kind.REMARK) -> float:
	var now := Time.get_ticks_msec()
	var wait := _last_stamp_at + roundi(STAMP_GAP * 1000.0) - now
	_last_stamp_at = now + maxi(wait, 0)
	if wait > 0:
		get_tree().create_timer(wait / 1000.0).timeout.connect(_land_stamp.bind(text, icon, kind))
	else:
		_land_stamp(text, icon, kind)
	return maxi(wait, 0) / 1000.0


func _land_stamp(text: String, icon: Texture2D, kind: Kind) -> void:
	var tilt := _tilt
	while absf(tilt - _tilt) < STAMP_TILT_CHANGE:
		tilt = TILT_DEGREES + randf_range(-STAMP_TILT_SPREAD, STAMP_TILT_SPREAD)
	_tilt = tilt
	_play_text(text, icon, kind, STAMP_HOLD_SECONDS)


func _play_text(text: String, icon: Texture2D, kind: Kind, hold: float) -> void:
	if not camera or not bus or _is_panel_open():
		return
	_text = text
	_icon = icon
	_color = COLORS[kind]
	_text_width = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	if _play:
		_play.kill()
	show()
	set_process(true)
	_process(0.0)
	_play = create_tween()
	if Settings.reduce_motion:
		stamp_scale = 1.0
		modulate.a = 0.0
		_play.tween_property(self, ^"modulate:a", 1.0, 0.15)
		_play.tween_interval(hold + 0.1)
		_play.tween_property(self, ^"modulate:a", 0.0, 0.2)
	else:
		stamp_scale = 1.6
		modulate.a = 0.0
		# Slam: it speeds up as it lands, fading in over the first 0.08 s.
		_play.tween_property(self, ^"stamp_scale", 0.92, 0.14).set_ease(Tween.EASE_IN)
		_play.parallel().tween_property(self, ^"modulate:a", 1.0, 0.08)
		# Spring back to full size, then hold.
		_play.tween_property(self, ^"stamp_scale", 1.0, 0.11).set_ease(Tween.EASE_OUT)
		_play.tween_interval(hold)
		# Go: shrink while fading out.
		_play.tween_property(self, ^"stamp_scale", 0.8, 0.2).set_ease(Tween.EASE_IN)
		_play.parallel().tween_property(self, ^"modulate:a", 0.0, 0.2).set_ease(Tween.EASE_IN)
	_play.tween_callback(_stop)
	queue_redraw()


func _draw() -> void:
	if not _icon:
		return
	draw_set_transform(Vector2.ZERO, deg_to_rad(_tilt), Vector2.ONE * stamp_scale)
	_draw_stamp(SHADOW_OFFSET, SHADOW_COLOR, SHADOW_COLOR)
	_draw_stamp(Vector2.ZERO, _color, OUTLINE_COLOR)


# The icon and the text centred on the origin, moved by offset, in fill with an outline.
func _draw_stamp(offset: Vector2, fill: Color, outline: Color) -> void:
	var left := offset.x - (ICON_SIZE + GAP + _text_width) * 0.5
	var icon_rect := Rect2(Vector2(left, offset.y - ICON_SIZE * 0.5), Vector2.ONE * ICON_SIZE)
	var baseline := Vector2(left + ICON_SIZE + GAP, offset.y + FONT_SIZE * CAP_HEIGHT * 0.5)
	# A texture has no outline, so it is drawn in the outline's colour all round.
	for i: int in 16:
		var ring := Vector2.from_angle(TAU * i / 16.0) * OUTLINE_PIXELS
		draw_texture_rect(_icon, Rect2(icon_rect.position + ring, icon_rect.size), false, outline)
	draw_string_outline(
		_font,
		baseline,
		_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		FONT_SIZE,
		int(OUTLINE_PIXELS * 2.0),
		outline
	)
	# Lucide's lines are 1.4 px at this size; drawn a little off-centre all round they read
	# as 2 px, beside the heavy text.
	for i: int in 8:
		var thicken := Vector2.from_angle(TAU * i / 8.0) * 0.3
		draw_texture_rect(_icon, Rect2(icon_rect.position + thicken, icon_rect.size), false, fill)
	draw_string(_font, baseline, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, fill)


# Half the stamp's untilted size at full scale, outline and shadow included.
func _get_half_size() -> Vector2:
	var width := ICON_SIZE + GAP + _text_width + OUTLINE_PIXELS * 2.0
	var height := ICON_SIZE + OUTLINE_PIXELS * 2.0
	return (Vector2(width, height) + SHADOW_OFFSET) * 0.5


func _is_panel_open() -> bool:
	return panels.any(func(panel: SidePanel) -> bool: return panel.visible)


func _stop() -> void:
	if _play:
		_play.kill()
	hide()
	set_process(false)


func _debug_show(kind: Kind) -> void:
	show_text(DEBUG_TEXTS[kind], DEBUG_ICONS[kind], kind)


func _debug_stamp() -> void:
	for i: int in 3:
		stamp(DEBUG_TEXTS[Kind.GAIN], DEBUG_ICONS[Kind.GAIN], Kind.GAIN)
