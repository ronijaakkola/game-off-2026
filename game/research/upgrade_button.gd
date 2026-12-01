class_name UpgradeButton
extends Control
## One upgrade in the research screen: a rounded square tile with its icon, and, where its
## title ends in a step ("Speed II", "Bigger portions II"), that step as a numeral on a chip
## across the tile's bottom edge. The icon is a line icon tinted for the state, or a
## rendered one ([RenderedIcon]) in its own colours, dimmed for the state. It shows its
## [enum Research.State] in the shades of its tree's race ([member palette]):
## researched is a solid fill in the race's colour with a line icon in its deep shade;
## available is dark, tinted toward the race's colour, with a border in it; can't afford is
## dark with a faint border in it, a dim icon and a red badge for what the player lacks;
## locked is dark and dim with a thin grey outline; and hidden, or in a stage not open yet, is
## a dark tile with a darker silhouette of its icon. Every tile is flat. Holding it down
## while available sweeps a fill up from the bottom; held for
## [constant HOLD_SECONDS] it tells its parent, which researches it, and once researched the
## fill fades off the lit tile as it pops. Letting go or leaving it first drains the fill.
## A press on one that can't be researched flashes its border, and pulses the badge of one
## the player can't afford. A press clicks; a hold that completes makes no second click, as
## researching has a sound of its own ([ResearchLab]). [method reveal] fades it in, as its
## tree or its stage opens. Under Reduce motion nothing pops or pulses; the fades and flashes
## stay. The pointer over it opens its [Tooltip] at once, above it, so it never covers the
## rows under it; the parent fills it ([UpgradeTooltip]).

## It was held down long enough to research it.
signal held

const SIZE := Vector2(52, 52)
const RADIUS := TilePaint.RADIUS
## A line icon's size, and a rendered one's, in pixels, centred on the tile.
const ICON_SIZE := 24.0
const RENDERED_ICON_SIZE := 36.0
## A rendered icon's tint while it can't be afforded, and while locked.
const RENDERED_UNAFFORDABLE_TINT := Color(0.62, 0.6, 0.72)
const RENDERED_LOCKED_TINT := Color(0.42, 0.4, 0.52)
## Seconds it has to be held to research it, and the fill takes to drain, easing out:
## after a let-go, and off the lit tile once researched.
const HOLD_SECONDS := 0.6
const DRAIN_SECONDS := 0.2
const DONE_SECONDS := 0.15
## The pop once researched, as the research count's: how big, and seconds up and back.
const POP_SCALE := 1.06
const POP_UP_SECONDS := 0.06
const POP_DOWN_SECONDS := 0.14
## A press it can't act on: seconds the border flash fades over, and the badge's pulse.
const FLASH_SECONDS := 0.3
const PULSE_SCALE := 1.15
const PULSE_UP_SECONDS := 0.07
const PULSE_DOWN_SECONDS := 0.13
## Seconds to fade in as its tree or its stage opens.
const REVEAL_SECONDS := 0.3
## Opened by an upgrade researched as the player watches, it keeps its locked look for
## this long, as that tile pops, then eases to its new one over this long.
const OPEN_DELAY := 0.2
const OPEN_SECONDS := 0.2
## The hold fill: the fuel's cyan, faint, as the other hold buttons' fills.
const HOLD_COLOR := Color(0.6, 0.949, 1.0, 0.35)
## What the player lacks, on the badge and on the card.
const LACKING_COLOR := Color("f24d66")

## An available tile's fill: dark, tinted this far toward the race's colour.
const AVAILABLE_COLOR := Color("281f47")
const AVAILABLE_TINT := 0.24
## The fills of can't afford, locked, and a silhouette (hidden, or its stage not open).
const UNAFFORDABLE_COLOR := Color("2f2757")
const LOCKED_COLOR := Color("2a2450")
const SILHOUETTE_COLOR := Color("211b45")
## A silhouette's icon.
const SILHOUETTE_INK := Color("0f0b24")
const TEXT_COLOR := Color("f4f1ff")
const BADGE_COLOR := Color("1b1740")
const BADGE_RADIUS := 8.0
const BADGE_ICON_SIZE := 10.0
const DOLLAR := preload("res://shared/icons/dollar_sign.svg")
const FLASK := preload("res://shared/icons/flask_conical.svg")
const TOOLTIP := preload("res://ui/tooltip/tooltip.tscn")
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]

## The race whose shades it shows in, its tree's ([member ResearchTree.palette]).
var palette := Race.Type.BLUE
var upgrade: Upgrade:
	set(value):
		upgrade = value
		if is_node_ready():
			_show_state()

var _state := Research.State.LOCKED
## What the player lacks for it, shown on the badge while it can't be afforded.
var _lacks_points := false
var _hover := false
var _holding := false
var _progress := 0.0
# Held to the end, and waiting for the parent's research to show as researched.
var _researching := false
var _drain: Tween
var _pop: Tween
# A press it can't act on, from 1 fading to 0, and the badge's size.
var _flash := 0.0
var _badge_scale := 1.0
var _nudge: Tween
var _reveal: Tween
# How much of its locked look still lies over the look it opens to, from 1 to 0, and the
# icon's colour then.
var _locked_over := 0.0
var _locked_ink := TEXT_COLOR
var _open: Tween
var _ink := TEXT_COLOR
var _icon := TextureRect.new()
# The step its chip shows, "" for none, and the numeral's colour.
var _step := ""
var _step_ink := TEXT_COLOR
var _badge_icon := TextureRect.new()
var _tooltip := TOOLTIP.instantiate() as Tooltip


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_icon)
	_badge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge_icon.size = Vector2.ONE * BADGE_ICON_SIZE
	_badge_icon.position = _badge_center() - _badge_icon.size * 0.5
	_badge_icon.modulate = LACKING_COLOR
	_badge_icon.pivot_offset = _badge_icon.size * 0.5
	add_child(_badge_icon)
	pivot_offset = SIZE * 0.5
	# Read tile after tile, it can't keep the pointer waiting.
	_tooltip.target = self
	_tooltip.rest_seconds = 0.0
	# Above it, so the tooltip covers neither the rows under it that this one opens nor the
	# tiles beside it.
	_tooltip.side = Tooltip.Side.ABOVE
	add_child(_tooltip)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _ready() -> void:
	# Godot turns processing on at ready for a script with _process(); it runs only held.
	set_process(false)
	_show_state()
	# A resized window scales the UI, so a rendered icon picks its size again.
	get_viewport().size_changed.connect(_show_state)


## Shows [param state]; [param lacks_points] says whether, unaffordable, the player lacks
## research points rather than only credits. With [param eased], a locked tile that opens
## eases to its new look, after [constant OPEN_DELAY].
func show_state(state: Research.State, lacks_points := false, eased := false) -> void:
	if state == _state and lacks_points == _lacks_points:
		return
	var open := state == Research.State.AVAILABLE or state == Research.State.UNAFFORDABLE
	var opening := eased and _state == Research.State.LOCKED and open
	if _open:
		_open.kill()
	_locked_over = 1.0 if opening else 0.0
	_locked_ink = _icon.modulate
	if opening:
		_open = create_tween()
		_open.tween_interval(OPEN_DELAY)
		var ease_open := _open.tween_method(_set_locked_over, 1.0, 0.0, OPEN_SECONDS)
		ease_open.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_state = state
	_lacks_points = lacks_points
	if state != Research.State.AVAILABLE and _holding:
		_set_holding(false)
	if state == Research.State.RESEARCHED and _researching:
		_researching = false
		_pop_tile()
	_show_state()


## Fades it in after [param delay] seconds, as its tree or its stage opens.
func reveal(delay: float) -> void:
	if _reveal:
		_reveal.kill()
	modulate.a = 0.0
	_reveal = create_tween()
	_reveal.tween_interval(delay)
	(
		_reveal
		. tween_property(self, ^"modulate:a", 1.0, REVEAL_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)


## The state it shows.
func get_state() -> Research.State:
	return _state


## Its tooltip, for the parent to fill.
func get_info_tooltip() -> Tooltip:
	return _tooltip


## How far the hold has filled it, from 0 to 1.
func get_hold_progress() -> float:
	return _progress


## The colour of a line from it once researched: its race's light shade.
func get_line_color() -> Color:
	return _shades()[&"line"]


## Its race's skin colour, for its fill and border.
func get_accent() -> Color:
	return Race.SKIN_COLORS[palette] if upgrade else Color.WHITE


## The step at the end of [param title] as a Roman numeral, "II" for "Speed 2" or for
## "Bigger portions II", or "" where it ends in none.
static func step_of(title: String) -> String:
	var last := title.get_slice(" ", title.get_slice_count(" ") - 1)
	if title.get_slice_count(" ") < 2:
		return ""
	if last.is_valid_int() and last.to_int() > 0 and last.to_int() < ROMAN.size():
		return ROMAN[last.to_int()]
	return last if last in ROMAN and not last.is_empty() else ""


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not click or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if click.pressed:
		Feedback.click_sound()
	if click.pressed and _state != Research.State.AVAILABLE:
		_nudge_tile()
	_set_holding(click.pressed and _state == Research.State.AVAILABLE)


# The fill sweeps up evenly while held.
func _process(delta: float) -> void:
	if not _holding:
		set_process(false)
		return
	_set_progress(minf(_progress + delta / HOLD_SECONDS, 1.0))
	if _progress < 1.0:
		return
	_holding = false
	set_process(false)
	_researching = true
	held.emit()
	_drain_fill(DONE_SECONDS)


func _notification(what: int) -> void:
	# Hidden while held, as when the screen closes, it never sees the release.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_holding = false
		_researching = false
		set_process(false)
		if _drain:
			_drain.kill()
		_set_progress(0.0)


func _set_holding(holding: bool) -> void:
	if holding == _holding:
		return
	_holding = holding
	set_process(holding)
	if holding:
		if _drain:
			_drain.kill()
	else:
		_drain_fill(DRAIN_SECONDS)


# Drains the fill over [param seconds], fast at first: the response to a let-go snaps.
func _drain_fill(seconds: float) -> void:
	if _drain:
		_drain.kill()
	if _progress <= 0.0:
		_researching = false
		return
	_drain = create_tween()
	(
		_drain
		. tween_method(_set_progress, _progress, 0.0, seconds)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	_drain.tween_callback(func() -> void: _researching = false)


func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()


# Swells a little and settles.
func _pop_tile() -> void:
	if Settings.reduce_motion:
		return
	if _pop:
		_pop.kill()
	scale = Vector2.ONE
	_pop = create_tween()
	_pop.tween_property(self, ^"scale", Vector2.ONE * POP_SCALE, POP_UP_SECONDS)
	(
		_pop
		. tween_property(self, ^"scale", Vector2.ONE, POP_DOWN_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


# A press it can't act on: the border flashes, and the badge of one the player can't afford
# pulses, so the player looks at what is lacking.
func _nudge_tile() -> void:
	if _nudge:
		_nudge.kill()
	_nudge = create_tween().set_parallel()
	_nudge.tween_method(_set_flash, 1.0, 0.0, FLASH_SECONDS).set_ease(Tween.EASE_OUT)
	if _state != Research.State.UNAFFORDABLE or Settings.reduce_motion:
		return
	_nudge.tween_method(_set_badge_scale, 1.0, PULSE_SCALE, PULSE_UP_SECONDS)
	(
		_nudge
		. tween_method(_set_badge_scale, PULSE_SCALE, 1.0, PULSE_DOWN_SECONDS)
		. set_delay(PULSE_UP_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _set_badge_scale(value: float) -> void:
	_badge_scale = value
	_badge_icon.scale = Vector2.ONE * value
	queue_redraw()


# The icon in its state's colour.
func _apply_ink() -> void:
	var ink := SILHOUETTE_INK if _silhouette() else _ink
	_icon.modulate = ink.lerp(_locked_ink, _locked_over)


func _set_locked_over(value: float) -> void:
	_locked_over = value
	_apply_ink()
	queue_redraw()


func _shades() -> Dictionary:
	return TilePaint.SHADES[palette]


func _silhouette() -> bool:
	return _state == Research.State.HIDDEN or _state == Research.State.SHUT


func _show_state() -> void:
	var shades := _shades()
	var ink := TEXT_COLOR
	match _state:
		Research.State.RESEARCHED:
			ink = shades[&"ink"]
		Research.State.UNAFFORDABLE:
			ink = Color(TEXT_COLOR, 0.45)
		Research.State.LOCKED:
			ink = Color(TEXT_COLOR, 0.4)
	_icon.texture = upgrade.icon if upgrade else null
	var rendered := upgrade != null and RenderedIcon.is_rendered(upgrade.icon)
	_icon.size = Vector2.ONE * (RENDERED_ICON_SIZE if rendered else ICON_SIZE)
	_icon.position = (SIZE - _icon.size) * 0.5
	if rendered:
		ink = _rendered_ink()
		# The window's UI scale is in the viewport's final transform, not the screen transform.
		var scale_on_screen := (
			get_viewport().get_final_transform().get_scale().x
			* get_global_transform_with_canvas().get_scale().x
		)
		_icon.texture = RenderedIcon.sized(
			upgrade.icon, RENDERED_ICON_SIZE * scale_on_screen, _silhouette()
		)
	_ink = ink
	_apply_ink()
	_step = "" if _silhouette() or not upgrade else step_of(upgrade.title)
	# The chip is dark on every tile, so its numeral is light, dimmed as the tile is.
	var dim := _state == Research.State.UNAFFORDABLE or _state == Research.State.LOCKED
	_step_ink = Color(TEXT_COLOR, 0.4) if dim else TEXT_COLOR
	_badge_icon.visible = _state == Research.State.UNAFFORDABLE
	_badge_icon.texture = FLASK if _lacks_points else DOLLAR
	var available := _state == Research.State.AVAILABLE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if available else CURSOR_ARROW
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, SIZE)
	var accent := get_accent()
	match _state:
		Research.State.RESEARCHED:
			var fill := accent.lightened(0.15) if _hover else accent
			TilePaint.body(self, rect, fill)
		Research.State.AVAILABLE:
			var fill := AVAILABLE_COLOR.lerp(accent, AVAILABLE_TINT)
			TilePaint.body(self, rect, fill)
			TilePaint.border(self, rect, accent.lightened(0.35) if _hover else accent, 2.0)
		Research.State.UNAFFORDABLE:
			TilePaint.body(self, rect, UNAFFORDABLE_COLOR)
			var edge := (0.6 if _hover else 0.4) + 0.4 * _flash
			TilePaint.border(self, rect, Color(accent, minf(edge, 1.0)), 1.5)
		Research.State.LOCKED:
			TilePaint.body(self, rect, LOCKED_COLOR)
			var edge := (0.28 if _hover else 0.16) + 0.3 * _flash
			TilePaint.border(self, rect, Color(1, 1, 1, edge), 1.0)
		_:
			_draw_silhouette(rect, 1.0)
	if _locked_over > 0.0:
		TilePaint.body(self, rect, Color(LOCKED_COLOR, _locked_over))
		TilePaint.border(self, rect, Color(1, 1, 1, 0.16 * _locked_over), 1.0)
	if _progress > 0.0:
		var filled := Rect2(0, SIZE.y * (1.0 - _progress), SIZE.x, SIZE.y * _progress)
		for part: PackedVector2Array in Geometry2D.intersect_polygons(
			TilePaint.rounded(rect, RADIUS), TilePaint.rect_points(filled)
		):
			draw_colored_polygon(part, HOLD_COLOR)
	if not _step.is_empty():
		_draw_chip(accent)
	if _state == Research.State.UNAFFORDABLE:
		var radius := BADGE_RADIUS * _badge_scale
		var ring := LACKING_COLOR.lerp(Color.WHITE, 0.5 * _flash)
		draw_circle(_badge_center(), radius, BADGE_COLOR, true, -1.0, true)
		draw_circle(_badge_center(), radius - 0.5, ring, false, 1.0, true)


# A rendered icon keeps its own colours, dimmed as a line icon is for the state.
func _rendered_ink() -> Color:
	match _state:
		Research.State.UNAFFORDABLE:
			return RENDERED_UNAFFORDABLE_TINT
		Research.State.LOCKED:
			return RENDERED_LOCKED_TINT
	return Color.WHITE


# The step's chip across the bottom edge: in the race's deep shade once researched and dark
# before, with a border in the race's colour, dimmed as the tile is.
func _draw_chip(accent: Color) -> void:
	var border := 1.0
	if _state == Research.State.UNAFFORDABLE:
		border = 0.5
	elif _state == Research.State.LOCKED:
		border = 0.35
	var researched := _state == Research.State.RESEARCHED
	var colors: Dictionary[StringName, Color] = {
		&"fill": _shades()[&"ink"] if researched else BADGE_COLOR,
		&"border": Color(accent, border),
		&"ink": _step_ink,
	}
	var font := get_theme_font(&"font", &"SmallStrongLabel")
	TilePaint.chip(self, Vector2(SIZE.x * 0.5, SIZE.y), _step, font, colors)


# The silhouette's flat tile, with a faint border under the pointer, at [param strength]
# over what is under it.
func _draw_silhouette(rect: Rect2, strength: float) -> void:
	TilePaint.body(self, rect, Color(SILHOUETTE_COLOR, strength))
	var edge := (0.12 if _hover else 0.0) + 0.3 * _flash
	if edge > 0.0:
		TilePaint.border(self, rect, Color(1, 1, 1, edge * strength), 1.0)


func _badge_center() -> Vector2:
	return Vector2(SIZE.x - 3.0, 3.0)


func _on_mouse_entered() -> void:
	if _state == Research.State.AVAILABLE:
		Feedback.hover_sound()
	_hover = true
	queue_redraw()


func _on_mouse_exited() -> void:
	_hover = false
	_set_holding(false)
	queue_redraw()
