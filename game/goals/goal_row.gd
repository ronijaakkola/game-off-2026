class_name GoalRow
extends VBoxContainer
## One goal in the goal panel: an icon, what to do and how far along it is, over a thin
## bar. The icon is an empty circle until the goal is met, then a green tick, and the bar
## turns green with it. A delivery goal shows its count ("12/50") and fills with it. A
## rating goal shows the recent rating ("4.2", or a dash before the first rating) on a bar of
## five stars, with a mark at the target. Any other goal shows only its text and icon.
## A failed goal's icon is a red cross. A goal to fetch something from a planet ([FetchGoal])
## ends its text on the planet's icon and name. As a goal on show is met, its tick lands
## ([TickPop]) and the bar's fill turns green over [constant MET_SECONDS].

const MET_COLOR := Color(0.549, 0.851, 0.4)
const FAILED_COLOR := Color(0.949, 0.302, 0.4)
const UNMET_ICON_COLOR := Color(0.957, 0.945, 1.0, 0.651)
const CIRCLE := preload("res://game/goals/icons/circle.svg")
const CIRCLE_CHECK := preload("res://shared/icons/circle_check.svg")
const CIRCLE_X := preload("res://shared/icons/circle_x.svg")
const NO_RATING := "–"
# The target mark on a rating goal's bar, in pixels wide.
const MARKER_WIDTH := 2.0
## Seconds the bar's fill takes to turn green as the goal is met.
const MET_SECONDS := 0.2

## The goal shown. The parent calls [method refresh] when it changes.
var goal: Goal:
	set(value):
		goal = value
		_shown = false
		if is_node_ready():
			refresh()

# The bar's fill, the row's own copy, and the colour it has until the goal is met.
var _fill: StyleBoxFlat
var _unmet_fill: Color
# Whether the goal has been shown, and whether it was met then: only a goal met while it
# shows lands its tick.
var _shown := false
var _met := false
var _tick: Tween
var _fill_fade: Tween


func _ready() -> void:
	var bar := %Bar as ProgressBar
	_fill = bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	_unmet_fill = _fill.bg_color
	bar.add_theme_stylebox_override(&"fill", _fill)
	refresh()


## Shows the goal as it stands now.
func refresh() -> void:
	if not goal:
		return
	var met := goal.is_met()
	var failed := goal.state == Goal.State.FAILED
	var just_met := met and _shown and not _met
	var met_changed := not _shown or met != _met
	_shown = true
	_met = met
	var icon := %Icon as TextureRect
	icon.texture = CIRCLE_CHECK if met else CIRCLE
	icon.self_modulate = MET_COLOR if met else UNMET_ICON_COLOR
	if failed:
		icon.texture = CIRCLE_X
		icon.self_modulate = FAILED_COLOR
	if met_changed:
		_show_met(met, just_met)
	var text := %TextLabel as Label
	text.text = goal.get_text()
	var planet := (goal as FetchGoal).planet if goal is FetchGoal else null
	(%PlanetIcon as PlanetIcon).planet = planet
	var named := %PlanetLabel as Label
	named.visible = planet != null
	named.text = planet.display_name if planet else ""
	# The planet's name takes the room left, so the icon sits right after the text, which
	# then asks for its whole width: a label that trims asks for none.
	text.size_flags_horizontal = Control.SIZE_FILL if planet else Control.SIZE_EXPAND_FILL
	text.text_overrun_behavior = (
		TextServer.OVERRUN_NO_TRIMMING if planet else TextServer.OVERRUN_TRIM_ELLIPSIS
	)
	var bar := %Bar as ProgressBar
	var value := %ValueLabel as Label
	var marker := %Marker as Control
	marker.visible = false
	bar.visible = true
	if goal is DeliveryCountGoal:
		var count := goal as DeliveryCountGoal
		value.text = "%d/%d" % [mini(count.delivered, count.target), count.target]
		bar.value = goal.get_progress()
	elif goal is EarnCreditsGoal:
		var credits := goal as EarnCreditsGoal
		var earned := mini(credits.earned, credits.target)
		value.text = (
			"%s/%s"
			% [CreditsCounter.format_credits(earned), CreditsCounter.format_credits(credits.target)]
		)
		bar.value = goal.get_progress()
	elif goal is RatingGoal:
		var rating := goal as RatingGoal
		value.text = "%.1f" % rating.rating if rating.rides > 0 else NO_RATING
		bar.value = rating.rating / Passenger.MAX_STARS
		var share := rating.target / Passenger.MAX_STARS
		marker.set_anchor_and_offset(SIDE_LEFT, share, -MARKER_WIDTH / 2.0)
		marker.set_anchor_and_offset(SIDE_RIGHT, share, MARKER_WIDTH / 2.0)
		marker.visible = true
	else:
		value.text = ""
		bar.visible = false
	value.visible = not value.text.is_empty()


# Colours the bar's fill for a goal [param met] or not. One [param just_met], as the player
# watches, lands its tick and turns the fill green over [constant MET_SECONDS].
func _show_met(met: bool, just_met: bool) -> void:
	for tween: Tween in [_tick, _fill_fade]:
		if tween:
			tween.kill()
	var icon := %Icon as Control
	icon.scale = Vector2.ONE
	icon.modulate.a = 1.0
	var color := MET_COLOR if met else _unmet_fill
	if not just_met:
		_fill.bg_color = color
		return
	_tick = TickPop.play(icon)
	_fill_fade = create_tween()
	_fill_fade.tween_property(_fill, ^"bg_color", color, MET_SECONDS)
