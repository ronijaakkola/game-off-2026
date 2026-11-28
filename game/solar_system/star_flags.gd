class_name StarFlags
extends Control
## The flags on the [StarChart]: a badge on the upper left of each star whose system holds
## something the player still has to do, a thing to fetch from one of its planets
## ([FetchGoal]) or the system itself to get to ([StarGoal]). They fade in over the last
## part of the pull back, as the links do ([StarLinks]), and out as it closes; a star still
## growing in has as much of its flag as it has grown.

const FLAG := preload("res://shared/icons/flag.svg")
## How far through the pull back the flags start to show.
const SHOWS_FROM := 0.75
## The badge's disc and its icon, in pixels across, and the rim's width.
const SIZE := 20.0
const ICON_SIZE := 12.0
const RIM_WIDTH := 1.0
## How far from the star's middle the badge sits, as a share of the star's radius on
## screen, and at least this many pixels.
const REACH := 1.15
const MIN_REACH := 16.0
const DISC_COLOR := Color(0.086, 0.071, 0.2)
const RIM_COLOR := Color(0.957, 0.945, 1.0, 0.35)
const ICON_COLOR := Color(0.957, 0.945, 1.0)

@export var star_chart: StarChart
@export var star_map: StarMap
## The goals whose systems are flagged.
@export var goals: GoalTracker


func _process(_delta: float) -> void:
	var shown := star_chart.get_progress() > SHOWS_FROM
	if shown or visible:
		visible = shown
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var strength := smoothstep(SHOWS_FROM, 1.0, star_chart.get_progress())
	var visited := star_map.get_visited()
	for system: StarSystem in _get_flagged():
		if system not in visited:
			continue
		var middle := camera.unproject_position(system.global_position)
		var edge := system.global_position + camera.global_basis.x * system.star_radius
		var radius := maxf(middle.distance_to(camera.unproject_position(edge)) * REACH, MIN_REACH)
		var at := (middle + Vector2(-1.0, -1.0).normalized() * radius).round()
		var alpha := strength * clampf(system.star.scale.x, 0.0, 1.0)
		draw_circle(at, SIZE * 0.5, Color(DISC_COLOR, alpha), true, -1.0, true)
		draw_circle(at, SIZE * 0.5, Color(RIM_COLOR, RIM_COLOR.a * alpha), false, RIM_WIDTH, true)
		var icon := Rect2(at - Vector2.ONE * ICON_SIZE * 0.5, Vector2.ONE * ICON_SIZE)
		draw_texture_rect(FLAG, icon, false, Color(ICON_COLOR, alpha))


# The systems that hold something still to do.
func _get_flagged() -> Array[StarSystem]:
	var flagged: Array[StarSystem] = []
	for goal: Goal in goals.get_goals():
		if goal.is_met():
			continue
		var system: StarSystem = null
		if goal is FetchGoal:
			system = (goal as FetchGoal).planet.star_system
		elif goal is StarGoal:
			system = (goal as StarGoal).system
		if system and system not in flagged:
			flagged.append(system)
	return flagged
