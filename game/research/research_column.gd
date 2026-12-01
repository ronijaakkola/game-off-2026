class_name ResearchColumn
extends Control
## One research tree in the research screen, on a faint card of its own: its icon, title and a chip
## in its colour ([member ResearchTree.palette]) counting the upgrades researched of all it has,
## over the tree drawn top to bottom, each upgrade at its tier and column, centred in the column.
## Every upgrade shows, one whose stage isn't open yet as a silhouette. A line runs from each
## upgrade to each one it requires, centre to centre under the tiles, or where that would
## cross another tile, from the side of the one it requires, half way up, to the nearest
## rounded corner of the other: lit in the tree's colour
## once that one is researched, a little brighter while it can be researched, and faint otherwise
## or into a stage that isn't open. As the player researches an upgrade, the lines from it
## light up over [constant LIGHT_SECONDS] and the tiles it opens ease to their new look
## ([method UpgradeButton.show_state]), both once its tile has popped. The parent places
## the rows, so every column's stages line up,
## sizes the card to the rows, and
## tells it each upgrade's state, which each tile's tooltip says ([UpgradeTooltip]). It passes on a
## tile held long enough; the parent researches it.

## [param upgrade]'s tile was held long enough to research it.
signal upgrade_held(upgrade: Upgrade)

## The tree's room inside the card, and the card's margin round it.
const INNER_WIDTH := 324.0
const MARGIN := Vector2(12, 8)
## Where the tiles start under the card's top edge, below the header.
const TILES_TOP := 48.0
## Pixels from one column's tiles to the next.
const COLUMN_PITCH := 68.0
const CARD_COLOR := Color(1, 1, 1, 0.07)
const CARD_BORDER := Color(1, 1, 1, 0.12)
const CARD_RADIUS := 8
const LINE_WIDTH := 2.0
const LIT_WIDTH := 3.0
## Pixels a line to a tile's corner runs on under it, so its end never shows a gap.
const CORNER_TUCK := 2.0
## How strong a lit line is.
const LIT_ALPHA := 0.8
const FAINT_LINE := Color(1, 1, 1, 0.08)
const OPEN_LINE := Color(1, 1, 1, 0.14)
## Seconds the lines from an upgrade take to light up once it is researched.
const LIGHT_SECONDS := 0.2
const FLASK := preload("res://shared/icons/flask_conical.svg")

## The full width of the card.
const WIDTH := INNER_WIDTH + MARGIN.x * 2.0

## The tree it shows.
var tree: ResearchTree

var _buttons: Array[UpgradeButton] = []
var _research: Research
# What the tooltips were last filled for, so they change only when that does.
var _credits := -1
var _points := -1
var _count: Label
var _card := StyleBoxFlat.new()
# The upgrade whose lines are lighting up, how far they have, from 0 to 1, and the tween.
var _lighting: Upgrade
var _lit := 1.0
var _light: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.bg_color = CARD_COLOR
	_card.border_color = CARD_BORDER
	_card.set_border_width_all(1)
	_card.set_corner_radius_all(CARD_RADIUS)


## Builds [param shown], each tier's tiles at the height [param row_tops] gives it, from the
## top of the tiles.
func build(shown: ResearchTree, row_tops: Array[float]) -> void:
	tree = shown
	custom_minimum_size.x = WIDTH
	var accent: Color = Race.SKIN_COLORS[shown.palette]
	add_child(_make_header(accent))
	var columns := 0
	for upgrade: Upgrade in shown.upgrades:
		columns = maxi(columns, upgrade.column + 1)
	var tree_width := (columns - 1) * COLUMN_PITCH + UpgradeButton.SIZE.x
	var left := MARGIN.x + (INNER_WIDTH - tree_width) * 0.5
	for upgrade: Upgrade in shown.upgrades:
		var button := UpgradeButton.new()
		button.palette = shown.palette
		button.upgrade = upgrade
		button.position = Vector2(
			left + upgrade.column * COLUMN_PITCH, TILES_TOP + row_tops[upgrade.tier]
		)
		button.held.connect(upgrade_held.emit.bind(upgrade))
		add_child(button)
		_buttons.append(button)


## Shows each upgrade's state from [param research], with [param credits] and
## [param points] the player has. Only what changed is redrawn, so the parent can call it
## every frame.
func show_state(research: Research, credits: int, points: int) -> void:
	var just_researched := _find_just_researched(research)
	_research = research
	var paid_with_changed := credits != _credits or points != _points
	_credits = credits
	_points = points
	var changed := false
	var done := 0
	for button: UpgradeButton in _buttons:
		var upgrade := button.upgrade
		var state := research.get_state(upgrade, credits, points)
		var before := button.get_state()
		button.show_state(state, points < upgrade.points, just_researched != null)
		if before != state or paid_with_changed:
			UpgradeTooltip.show(button.get_info_tooltip(), upgrade, state, credits, points)
		changed = changed or before != state
		if state == Research.State.RESEARCHED:
			done += 1
	var text := "%d/%d" % [done, _buttons.size()]
	if _count.text != text:
		_count.text = text
	if just_researched:
		_light_up(just_researched)
	if changed:
		queue_redraw()


# The one upgrade researched since the states were last shown, or null: none, or several at
# once, as a debug button does, or the first time they show.
func _find_just_researched(research: Research) -> Upgrade:
	if _research == null:
		return null
	var found: Upgrade = null
	for button: UpgradeButton in _buttons:
		var researched := research.is_researched(button.upgrade)
		if researched and button.get_state() != Research.State.RESEARCHED:
			if found:
				return null
			found = button.upgrade
	return found


# Lights the lines from [param upgrade] once its tile has popped.
func _light_up(upgrade: Upgrade) -> void:
	if _light:
		_light.kill()
	_lighting = upgrade
	_set_lit(0.0)
	_light = create_tween()
	_light.tween_interval(UpgradeButton.OPEN_DELAY)
	_light.tween_method(_set_lit, 0.0, 1.0, LIGHT_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)


func _set_lit(value: float) -> void:
	_lit = value
	queue_redraw()


## Fades in the tiles from [param first_row] down after [param delay] seconds, each row
## [param stagger] seconds after the one above.
func reveal_rows(first_row: int, delay: float, stagger: float) -> void:
	for button: UpgradeButton in _buttons:
		if button.upgrade.tier >= first_row:
			button.reveal(delay + (button.upgrade.tier - first_row) * stagger)


## The tile of [param upgrade], or null where it isn't in this tree.
func get_button(upgrade: Upgrade) -> UpgradeButton:
	for button: UpgradeButton in _buttons:
		if button.upgrade == upgrade:
			return button
	return null


func _draw() -> void:
	draw_style_box(_card, Rect2(Vector2.ZERO, size))
	# Faint lines first, so a lit one crossing them stays whole.
	for lit: bool in [false, true]:
		for button: UpgradeButton in _buttons:
			for required: Upgrade in button.upgrade.requires:
				var from := get_button(required)
				if from and _is_lit_link(from, button) == lit:
					_draw_link(from, button)


func _draw_link(from: UpgradeButton, to: UpgradeButton) -> void:
	var ends := _link_ends(from, to)
	var start := ends[0]
	var end := ends[1]
	if to.get_state() == Research.State.SHUT:
		draw_line(start, end, FAINT_LINE, LINE_WIDTH, true)
		return
	if _is_lit(from.upgrade):
		var lit := _lit if from.upgrade == _lighting else 1.0
		var color := OPEN_LINE.lerp(Color(from.get_line_color(), LIT_ALPHA), lit)
		draw_line(start, end, color, lerpf(LINE_WIDTH, LIT_WIDTH, lit), true)
		return
	var state := from.get_state()
	var open := state == Research.State.AVAILABLE or state == Research.State.UNAFFORDABLE
	draw_line(start, end, OPEN_LINE if open else FAINT_LINE, LINE_WIDTH, true)


# Where the line from [param from] to [param to] starts and ends: centre to centre, or where
# that would cross another tile, from [param from]'s side facing [param to], half way up, to
# the middle of [param to]'s rounded corner facing [param from], a little under the tile so
# no gap shows. Where that crosses one too, centre to centre all the same.
func _link_ends(from: UpgradeButton, to: UpgradeButton) -> PackedVector2Array:
	var half := UpgradeButton.SIZE * 0.5
	var start := from.position + half
	var end := to.position + half
	if not _crosses_a_tile(start, end, [from, to]):
		return PackedVector2Array([start, end])
	var toward := (end - start).sign()
	var side := start + Vector2(toward.x * half.x, 0)
	var arc := half - Vector2.ONE * UpgradeButton.RADIUS * (1.0 - sqrt(0.5))
	var corner := end - toward * arc
	corner += side.direction_to(corner) * CORNER_TUCK
	if _crosses_a_tile(side, corner, [from, to]):
		return PackedVector2Array([start, end])
	return PackedVector2Array([side, corner])


# Whether the line from [param start] to [param end] crosses a tile other than [param ends].
func _crosses_a_tile(start: Vector2, end: Vector2, ends: Array[UpgradeButton]) -> bool:
	for button: UpgradeButton in _buttons:
		if button in ends:
			continue
		var rect := Rect2(button.position, UpgradeButton.SIZE)
		var corners: Array[Vector2] = [
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]
		for i: int in corners.size():
			var edge_end := corners[(i + 1) % corners.size()]
			if Geometry2D.segment_intersects_segment(start, end, corners[i], edge_end) != null:
				return true
	return false


# Whether the line from [param from] to [param to] is lit: drawn last, so it stays whole.
func _is_lit_link(from: UpgradeButton, to: UpgradeButton) -> bool:
	return _is_lit(from.upgrade) and to.get_state() != Research.State.SHUT


func _is_lit(upgrade: Upgrade) -> bool:
	return _research != null and _research.is_researched(upgrade)


# The tree's icon and title at the left and the progress chip at the right.
func _make_header(accent: Color) -> Control:
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = Vector2(MARGIN.x, MARGIN.y + 2.0)
	header.size = Vector2(INNER_WIDTH, 20)
	header.add_theme_constant_override(&"separation", 6)
	var tree_icon := TextureRect.new()
	tree_icon.texture = tree.icon
	tree_icon.modulate = accent
	tree_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tree_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tree_icon.custom_minimum_size = Vector2(14, 14)
	# 2 px under the middle of the header, where it is level with the title's capitals.
	var nudge := MarginContainer.new()
	nudge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nudge.add_theme_constant_override(&"margin_top", 4)
	nudge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nudge.add_child(tree_icon)
	header.add_child(nudge)
	var label := Label.new()
	label.theme_type_variation = &"StrongLabel"
	label.text = tree.title
	# 1 px under the middle too, which puts its capitals level with the icon.
	var label_nudge := MarginContainer.new()
	label_nudge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_nudge.add_theme_constant_override(&"margin_top", 2)
	label_nudge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nudge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label_nudge.add_child(label)
	header.add_child(label_nudge)
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent, 0.18)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	chip.add_theme_stylebox_override(&"panel", style)
	chip.custom_minimum_size.y = 20
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	var icon := TextureRect.new()
	icon.texture = FLASK
	icon.modulate = accent
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(11, 11)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	_count = Label.new()
	_count.theme_type_variation = &"SmallStrongLabel"
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_count)
	chip.add_child(row)
	header.add_child(chip)
	return header
