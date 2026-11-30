class_name HeadquartersTrip
extends Node
## What fetching The Boss's briefcase and bowtie leads to ([BossPickUp]). Once both are
## fetched and [constant CALL_SECONDS] of play have passed with nothing else going on, The
## Boss's transmission opens by itself: they are ready, and have sent the coordinates of the
## company headquarters' star system. Answered, a goal to go there joins The Boss's
## ([StarGoal]). The next time the star chart opens ([StarTravel], which asks [method
## is_due] and has [method reveal] open it), the HUD goes first; over the chart the
## headquarters' star, a black hole, grows in before the first star, and the HUD comes
## back. From then on it is a star the bus can go to ([method StarMap.show_headquarters]),
## and the goal is done once the bus docks there. Under Reduce motion the star cuts in.
## Its planet waits at the top of its orbit until the bus first comes.
## A save keeps how far it has got ([signal changed]): a run left during the call or the
## reveal has it again.

## How far it has got changed, for a save game.
signal changed

enum Stage { WAITING, SENT, SHOWN, ARRIVED }

## Seconds of play from the last thing fetched until The Boss's transmission opens.
const CALL_SECONDS := 3.0
const CALL_TEXT := (
	"Now. NOW I'M [shake rate=20 level=5]READY[/shake]! [money]Promotion[/money], here I "
	+ "[shout]COME[/shout]! I sent coordinates of the company headquarters star system to your "
	+ " navigation device. \n\nFly there [shake rate=20 level=5]NOW![/shake] NO! "
	+ "[shout]IMMEDIATELY![/shout]"
)
const CALL_ANSWER := "I guess I have to... boss."
const GOAL_TEXT := "Use a stargate to travel to the HQ"
## Seconds the chart holds before it slides over, the star takes to grow, and the chart
## holds again before the HUD comes back.
const HOLD_SECONDS := 0.4
## Seconds the chart takes to slide over to where the star grows in.
const PAN_SECONDS := 1.2
const GROW_SECONDS := 2.2
const SETTLE_SECONDS := 0.9
## How small the star starts: a body at no size at all has no transform to draw with.
const START_SIZE := 0.001
const DEBUG_FETCH_TEXT := "Fetch The Boss's things"

@export var boss_pick_up: BossPickUp
## The Boss's goals, which the one to go to the headquarters joins.
@export var goals: GoalTracker
@export var transmission_panel: TransmissionPanel
@export var cabin: Cabin
@export var star_map: StarMap
@export var star_chart: StarChart
@export var hud: HudLayout

var _stage := Stage.WAITING
# Seconds of play since everything was fetched, with nothing else going on.
var _seconds := 0.0
var _calling := false
var _goal: StarGoal


func _ready() -> void:
	DebugPanel.add_button(DEBUG_FETCH_TEXT, _debug_fetch, self, Progression.DEBUG_GROUP)


func _process(delta: float) -> void:
	_hold_home()
	if _stage != Stage.WAITING or _calling or not _is_all_fetched():
		_seconds = 0.0
		return
	# The Boss waits for a stop, another call or the star chart to be over.
	if transmission_panel.is_open() or star_chart.is_open() or cabin.is_stopping():
		return
	_seconds += delta
	if _seconds >= CALL_SECONDS:
		_call()


## Whether the headquarters' star is still to grow in on the star chart.
func is_due() -> bool:
	return _stage == Stage.SENT and star_map.headquarters != null


## Opens the star chart with the HUD gone, grows the headquarters' star in on it, and
## brings the HUD back. It returns once the HUD is in, with the chart open.
func reveal() -> void:
	var star := star_map.headquarters.star
	# No clicks while the HUD goes: the chart covers the screen itself once it opens.
	hud.cover()
	await hud.hide_all()
	# On the chart from the start, so the camera leaves it room.
	star.scale = Vector3.ONE * START_SIZE
	star_map.show_headquarters()
	await star_chart.open()
	# Over halfway from the star to the next one, so both show with room round them.
	var beside := star_map.get_visited()[1].position
	var over := star_map.headquarters.position.lerp(beside, 0.5)
	if Settings.reduce_motion:
		star.scale = Vector3.ONE
		await star_chart.pan_to(over, 0.0)
	else:
		await _pause(HOLD_SECONDS)
		await star_chart.pan_to(over, PAN_SECONDS)
		var grow := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grow.tween_property(star, ^"scale", Vector3.ONE, GROW_SECONDS)
		await grow.finished
		await _pause(SETTLE_SECONDS)
	_stage = Stage.SHOWN
	changed.emit()
	hud.reveal_bars()
	await hud.reveal([HudLayout.Part.RESOURCE_BAR, HudLayout.Part.ON_BOARD, HudLayout.Part.STATION])


## Whether the bus has docked at the headquarters' planet.
func has_arrived() -> bool:
	return _stage == Stage.ARRIVED


## How far it has got, for a save game.
func to_save() -> Dictionary:
	return {"stage": _stage}


## Puts back what [method to_save] gave, after The Boss's goals are back
## ([method BossPickUp.load_save]).
func load_save(saved: Dictionary) -> void:
	_stage = clampi(int(saved.get("stage", 0)), 0, Stage.size() - 1) as Stage
	if not boss_pick_up.is_built() or not star_map.headquarters:
		_stage = Stage.WAITING
	if _stage >= Stage.SHOWN:
		star_map.show_headquarters()
	if _stage >= Stage.SENT:
		_give_goal()


# Until the bus first comes, the headquarters' planet waits at the top of its orbit as the
# screen shows it, so that is where the player first sees it.
func _hold_home() -> void:
	var headquarters := star_map.headquarters
	var camera := get_viewport().get_camera_3d()
	if not headquarters or not camera or _stage == Stage.ARRIVED:
		return
	if star_map.get_current() == headquarters:
		return
	# Up the screen from the hole, on the orbit plane: the camera looks at it from an angle.
	var up := -RouteStop.flat(camera.global_basis.z).normalized()
	var home := headquarters.home
	var turn := rad_to_deg(atan2(-up.z, up.x)) - home.start_angle
	home.orbit_time = fposmod(turn, 360.0) / 360.0 * home.orbit_period


# Whether The Boss has everything they sent the player for.
func _is_all_fetched() -> bool:
	if not boss_pick_up.is_built() or not star_map.headquarters:
		return false
	var fetched := false
	for goal: Goal in goals.get_goals():
		if goal is FetchGoal:
			if not goal.is_met():
				return false
			fetched = true
	return fetched


# The Boss's transmission opens by itself, and answered, gives the goal.
func _call() -> void:
	_calling = true
	var ready := Transmission.from_boss(true)
	ready.outfit = BossPassenger.DRESSED_TYPE
	ready.caller_name = GoalsMetCall.CALLER
	ready.text = CALL_TEXT
	ready.accept_text = CALL_ANSWER
	transmission_panel.open(ready)
	await transmission_panel.answered
	_calling = false
	_stage = Stage.SENT
	_give_goal()
	changed.emit()


# The goal to go to the headquarters joins The Boss's: done already, once the bus has been.
func _give_goal() -> void:
	_goal = StarGoal.new(GOAL_TEXT, star_map.headquarters)
	if _stage == Stage.ARRIVED:
		_goal.state = Goal.State.COMPLETED
	else:
		_goal.completed.connect(_on_arrived)
	goals.add(_goal)


func _on_arrived() -> void:
	_stage = Stage.ARRIVED
	changed.emit()


# Waits [param seconds] of play.
func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# Fetches whatever The Boss still has the player fetch, as docking where it is does.
func _debug_fetch() -> void:
	for goal: Goal in goals.get_goals():
		if goal is FetchGoal:
			goal.bus_docked((goal as FetchGoal).planet)
