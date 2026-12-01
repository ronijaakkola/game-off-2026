class_name HeadquartersSearch
extends Node
## What the bus's first docking at the headquarters' planet leads to ([HeadquartersTrip]).
## The route, the bus, the camera and the HUD are out of the player's hands at once, and
## [constant ARRIVE_SECONDS] later The Boss's transmission opens by itself: the HQ used to
## be somewhere round here, and they mark it on the map. Answered, the player has the bus
## again, a goal to find the HQ joins The Boss's ([SpotGoal]), and a spot beside the black
## hole, in its hot zone, shows as a castaway's hop location does ([FlybyZone]). The hole
## itself stops the bus short of it, as any star does ([HeatZone]).
## The moment the bus is in the spot under its own power, not towed through it, it stops,
## and stays out of the player's hands. Someone the player doesn't know calls: the
## notice's Answer opens their transmission, and left for [constant ANSWER_SECONDS] it
## opens by itself. It is the CEO, in three parts on one
## screen; once the last is answered [signal call_closed] says so, for what comes next.
## A save keeps whether the spot is marked ([signal changed]); a run saves only at a
## planet, so one continued has the bus back there with the spot still to find.

## How far it has got changed, for a save game.
signal changed
## The CEO's transmission has closed, with the bus still held.
signal call_closed

enum Stage { WAITING, SEARCHING, FOUND }

## Seconds from the bus docking until The Boss's transmission opens.
const ARRIVE_SECONDS := 2.0
const BOSS_TEXT := (
	"Hmm, this place was [wave amp=20 freq=5]darker[/wave] than I remembered. Anyhow, the "
	+ "headquarters used to be somewhere around there. I will mark it on the map. \n\nKeep "
	+ "moving. [shake rate=20 level=5]Keep moving[/shake]. I can already see my "
	+ "[money]FUTURE[/money]!"
)
const BOSS_ANSWER := "On it, boss"
const GOAL_TEXT := "Find the HQ"
## How far left of the black hole the spot is, as the screen shows it, and how near the bus
## has to come, in units.
const SPOT_DISTANCE := 4.0
const SPOT_RADIUS := 0.9
## Seconds of play the CEO's call notice shows, unanswered, before it opens by itself.
const ANSWER_SECONDS := 10.0
## What the CEO says, part by part, and the player's answer to each.
const CEO_OPENING := (
	"We have been expecting you. No, not [shake rate=20 level=5]you[/shake], you [shake "
	+ "rate=20 level=5]useless [color=#FFA500]orange snail[/color][/shake], but [fade start=0 "
	+ "length=12]you[/fade], our newest employee. We have seen your statistics and "
	+ "performance, and they have been excellent. We have an offer for you that you [wave "
	+ "amp=20 freq=5]cannot refuse.[/wave]"
)
const CEO_OPENING_ANSWER := "Sure... the real boss?"
const CEO_OFFER := (
	"We want to [money]promote[/money] you to be the [money]new boss[/money] of this area of "
	+ "space. You would take all responsibilities from this [color=#FFA500][shake rate=20 "
	+ "level=5]snail[/shake][/color] immediately. \n\nDo you accept?"
)
const CEO_OFFER_ANSWER := "But... what happens to the boss?"
const CEO_PRICE := (
	"That is why we are [shake rate=20 level=5][fade start=0 length=12]here[/fade][/shake]. "
	+ "When employees are not needed anymore, they will be disposed to this black hole you can "
	+ "see from the window of your bus. This is done to protect the intellectual property of "
	+ "this company.\n\nKick the [color=#FFA500][shake rate=20 level=5]snail[/shake][/color] "
	+ "out, and the [money]promotion[/money] is yours."
)
const CEO_PRICE_ANSWER := "I need a moment to think..."

@export var trip: HeadquartersTrip
@export var bus: FrameshiftBus
@export var rig: CameraRig
@export var hud: HudLayout
## The Boss's goals, which the one to find the HQ joins.
@export var goals: GoalTracker
@export var transmission_panel: TransmissionPanel
@export var notices: NoticeStack
## Shows the spot to find.
@export var zone: FlybyZone
@export var star_map: StarMap
## The Boss waits for the chart the bus came by to close.
@export var star_chart: StarChart
## Close as the CEO calls, since their notice hides behind an open panel.
@export var planet_panel: PlanetPanel
@export var bus_panel: BusPanel

var _stage := Stage.WAITING
# Whether The Boss's call or the CEO's is under way.
var _busy := false
# The CEO's call notice while it rings, and the seconds of play it has shown unanswered.
var _notice: Notice
var _ringing_seconds := 0.0


func _process(delta: float) -> void:
	if _notice:
		# Only while the player can see it.
		if _notice.is_visible_in_tree():
			_ringing_seconds += delta
		if _ringing_seconds >= ANSWER_SECONDS:
			_notice.dismiss()
			_open_ceo()
	var free := not transmission_panel.is_open() and not star_chart.is_open()
	if _stage == Stage.WAITING and not _busy and trip.has_arrived() and bus.is_at_planet() and free:
		_meet()


## How far it has got, for a save game: the CEO's call isn't kept.
func to_save() -> Dictionary:
	return {"stage": mini(_stage, Stage.SEARCHING)}


## Puts back what [method to_save] gave, after the trip is back
## ([method HeadquartersTrip.load_save]).
func load_save(saved: Dictionary) -> void:
	_stage = clampi(int(saved.get("stage", 0)), 0, Stage.SEARCHING) as Stage
	if not trip.has_arrived():
		_stage = Stage.WAITING
	if _stage == Stage.SEARCHING:
		_search()


## Whether the spot is marked and still to find.
func is_searching() -> bool:
	return _stage == Stage.SEARCHING


## Where the spot to find is, in global space: left of the black hole on screen.
func get_spot() -> Vector3:
	var left := -Vector3(rig.global_basis.x.x, 0.0, rig.global_basis.x.z).normalized()
	return star_map.headquarters.global_position + left * SPOT_DISTANCE


# Docked at the headquarters' planet: The Boss's transmission opens by itself, and answered,
# hands the bus back with the spot to find.
func _meet() -> void:
	_busy = true
	_hold(true)
	hud.cover()
	await get_tree().create_timer(ARRIVE_SECONDS, false).timeout
	var call := Transmission.from_boss(true)
	call.outfit = BossPassenger.DRESSED_TYPE
	call.caller_name = GoalsMetCall.CALLER
	call.text = BOSS_TEXT
	call.accept_text = BOSS_ANSWER
	transmission_panel.open(call)
	await transmission_panel.answered
	_stage = Stage.SEARCHING
	_search()
	hud.uncover()
	_hold(false)
	_busy = false
	changed.emit()


# The goal to find the HQ joins The Boss's, and its spot shows beside the black hole.
func _search() -> void:
	var spot := get_spot()
	var goal := SpotGoal.new(GOAL_TEXT, spot, SPOT_RADIUS, bus)
	goal.completed.connect(_on_found)
	goals.add(goal)
	zone.mark(spot, SPOT_RADIUS)


# In the spot: the bus stops and stays held, and someone the player doesn't know calls.
func _on_found() -> void:
	_busy = true
	_stage = Stage.FOUND
	bus.cancel_course()
	if planet_panel.get_planet():
		planet_panel.close()
	if bus_panel.is_open():
		bus_panel.close()
	_hold(true)
	hud.cover()
	zone.unmark()
	_ringing_seconds = 0.0
	_notice = notices.announce_transmission(_get_ceo_call(), false)
	_notice.action_pressed.connect(_open_ceo)


# The CEO's transmission opens, answered or by itself, and closes with the bus still held.
func _open_ceo() -> void:
	_notice = null
	transmission_panel.open(_get_ceo_call())
	await transmission_panel.answered
	call_closed.emit()


# The CEO's transmission: three parts on one screen.
func _get_ceo_call() -> Transmission:
	var opening := Transmission.from_ceo()
	opening.text = CEO_OPENING
	opening.accept_text = CEO_OPENING_ANSWER
	var offer := Transmission.from_ceo()
	offer.text = CEO_OFFER
	offer.accept_text = CEO_OFFER_ANSWER
	var price := Transmission.from_ceo()
	price.text = CEO_PRICE
	price.accept_text = CEO_PRICE_ANSWER
	opening.then = offer
	offer.then = price
	return opening


# Takes the route, the bus and the camera out of the player's hands, or gives them back.
func _hold(held: bool) -> void:
	bus.route_locked = held
	bus.grounded = held
	rig.locked = held
