class_name BossGoalRows
extends MarginContainer
## Where The Boss still has the player go, in rows under their card on the On board panel,
## starting under the card's text: for each thing to fetch ([FetchGoal]) its planet's icon
## and name, its star's name in brackets and, at the right, an icon of the thing; for the
## way to the headquarters ([StarGoal]) its planet, its star and a flag. One row each, in
## the order [member goals] gave them, which is no order to do them in. A row whose goal is
## met goes grey, a tick in its planet's place and a line through its names. The rows fade
## in when the first of them comes.

const CHECK := preload("res://shared/icons/circle_check.svg")
const FLAG := preload("res://shared/icons/flag.svg")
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
var _fade: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"margin_left", TourStrip.INDENT)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override(&"separation", ROW_GAP)
	add_child(_rows)
	if goals:
		goals.goal_added.connect(_fill.unbind(1))
		goals.goal_removed.connect(_fill.unbind(1))
		goals.goal_changed.connect(_fill.unbind(1))
	_fill()


func _fill() -> void:
	var had_rows := _rows.get_child_count() > 0
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	if goals:
		for goal: Goal in goals.get_goals():
			var fetch := goal as FetchGoal
			var trip := goal as StarGoal
			if fetch:
				_rows.add_child(
					_make_row(fetch.planet, THING_ICONS.get(fetch.thing), goal.is_met())
				)
			elif trip and not trip.system.get_planets().is_empty():
				_rows.add_child(_make_row(trip.system.get_planets()[0], FLAG, goal.is_met()))
	# No rows, no gap under the card.
	var gap := 0 if _rows.get_child_count() == 0 else TourStrip.GAP_ABOVE
	add_theme_constant_override(&"margin_top", gap)
	# The Boss gives their goals a while after boarding.
	if not had_rows and gap > 0:
		_fade_in()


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
