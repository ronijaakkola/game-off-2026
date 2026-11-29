class_name BossGoalRows
extends MarginContainer
## Where The Boss still has the player go, in rows under their card on the On board panel,
## starting under the card's text: for each thing to fetch ([FetchGoal]) its planet's icon
## and name, its star's name in brackets and, at the right, an icon of the thing. One row
## each, in the order [member goals] gave them, which is no order to do them in. A row whose
## goal is met goes grey, a tick in its planet's place and a line through its names. The
## rows fade in when the first of them comes. Once the way to the headquarters ([StarGoal])
## joins, as the player answers The Boss's call, the rows fade out and fold away, and none
## come back.

const CHECK := preload("res://shared/icons/circle_check.svg")
## The icon of each thing The Boss has fetched.
const THING_ICONS: Dictionary[String, Texture2D] = {
	BossPickUp.BRIEFCASE: preload("res://game/passengers/icons/briefcase.svg"),
	BossPickUp.BOWTIE: preload("res://game/passengers/icons/bow_tie.svg"),
}
const THING_SIZE := 12.0
const ROW_GAP := 6
const DIM := Color(0.957, 0.945, 1.0, 0.651)

## The goals it shows those of The Boss's from. Set it before the rows are in the tree.
var goals: GoalTracker

var _rows := VBoxContainer.new()
# Holds the rows and clips them as they fold away.
var _slot := Control.new()
var _fade: Tween
var _fold_tween: Tween
var _fold := 1.0
var _leaving := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"margin_left", TourStrip.INDENT)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override(&"separation", ROW_GAP)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.clip_contents = true
	_slot.add_child(_rows)
	add_child(_slot)
	_rows.minimum_size_changed.connect(_fit_slot)
	_slot.resized.connect(_fit_slot)
	if goals:
		goals.goal_added.connect(_fill.unbind(1))
		goals.goal_removed.connect(_fill.unbind(1))
		goals.goal_changed.connect(_fill.unbind(1))
	_fill()


func _fill() -> void:
	if _leaving:
		return
	var had_rows := _rows.get_child_count() > 0
	if _has_headquarters():
		_leave(had_rows)
		return
	_clear()
	if goals:
		for goal: Goal in goals.get_goals():
			var fetch := goal as FetchGoal
			if fetch:
				_rows.add_child(
					_make_row(fetch.planet, THING_ICONS.get(fetch.thing), goal.is_met())
				)
	_set_fold(1.0)
	# The Boss gives their goals a while after boarding.
	if not had_rows and _rows.get_child_count() > 0:
		_fade_in()


func _has_headquarters() -> bool:
	if not goals:
		return false
	for goal: Goal in goals.get_goals():
		if goal is StarGoal:
			return true
	return false


# Fades the rows out while folding their height away, gap included, then lets them go.
# Under Reduce motion, or with no rows on show, they go at once.
func _leave(shown: bool) -> void:
	_leaving = true
	if _fade:
		_fade.kill()
	if not shown or Settings.reduce_motion:
		_clear()
		_set_fold(1.0)
		return
	_fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade.tween_property(self, ^"modulate:a", 0.0, PassengerCard.EXIT_SECONDS)
	_fold_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_fold_tween.tween_method(_set_fold, _fold, 0.0, PassengerCard.FOLD_SECONDS)
	_fold_tween.tween_callback(_clear)


func _clear() -> void:
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_fit_slot()


func _set_fold(value: float) -> void:
	_fold = value
	_fit_slot()


# The slot is as tall as the rows, times the fold, and so is the gap above it: no rows,
# no gap under the card.
func _fit_slot() -> void:
	var needed := _rows.get_combined_minimum_size()
	if _rows.get_child_count() == 0:
		needed = Vector2.ZERO
	_rows.size = Vector2(maxf(_slot.size.x, needed.x), needed.y)
	var fitted := Vector2(needed.x, roundf(needed.y * _fold))
	if _slot.custom_minimum_size != fitted:
		_slot.custom_minimum_size = fitted
	var gap := 0 if needed.y == 0.0 else roundi(TourStrip.GAP_ABOVE * _fold)
	add_theme_constant_override(&"margin_top", gap)


func _make_row(planet: Planet, thing: Texture2D, met: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	if met:
		row.add_child(_make_texture(CHECK, TourStrip.ICON_SIZE, TourStrip.FAINT))
	else:
		var icon := PlanetIcon.new()
		icon.custom_minimum_size = Vector2.ONE * TourStrip.ICON_SIZE
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.planet = planet
		row.add_child(icon)
	var title := _make_label(planet.display_name, TourStrip.FAINT if met else Color.WHITE)
	row.add_child(title)
	var star := ""
	if planet.star_system:
		star = "(%s)" % planet.star_system.display_name
		row.add_child(_make_label(star, TourStrip.FAINT if met else DIM))
	if met:
		_strike(title, row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	if thing:
		row.add_child(_make_texture(thing, THING_SIZE, TourStrip.FAINT if met else DIM))
	return row


# Draws a line through [param title] and the label after it in [param row], if any. It is
# drawn by a child of the title, so it lies over the text, and a row lays out no such child.
func _strike(title: Label, row: HBoxContainer) -> void:
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(line)
	line.draw.connect(
		func() -> void:
			var last := row.get_child(title.get_index() + 1) as Label
			var end := (last.position.x + last.size.x - title.position.x) if last else title.size.x
			var y := roundf(title.size.y * 0.5) + 0.5
			line.draw_line(Vector2(-1.0, y), Vector2(end + 1.0, y), DIM, 1.0)
	)
	row.sort_children.connect(line.queue_redraw)


func _make_texture(texture: Texture2D, side: float, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.self_modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"StrongLabel"
	label.add_theme_font_size_override(&"font_size", TourStrip.FONT_SIZE)
	label.add_theme_color_override(&"font_color", color)
	label.text = text
	return label


func _fade_in() -> void:
	if _fade:
		_fade.kill()
	modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 1.0, TourStrip.FADE_SECONDS)
