class_name BossRemarks
extends Node
## What The Boss says from their seat once they are on board ([BossPickUp]): each a notice
## that talks ([method NoticeStack.say]), one at a time, while the game plays on: a new line
## clears the one showing first. Some are said once in a run, and wait for another of
## their kind to go: as their briefcase and their bowtie are fetched,
## the first time the bus comes to each star with them,
## halfway to the spot the HQ is marked at ([HeadquartersSearch]), and when the player
## tries to kick them off ([BossKick], which it hands the [member passenger_panel]). The
## rest are about how the player drives, and are dropped while a once-only line shows or
## waits: a stop that fetches nothing, a tow, honking over and over, a warp, a hot bus and
## a bus left standing.
## Nothing is said while a transmission or the star chart is open, or while the route is out
## of the player's hands. A save keeps which of the once-only lines are said, by their
## names in [enum Once], so editing a line's text leaves saves alone, and that the kick was
## refused, from the moment it was ([signal changed]).

## A once-only line was said, or the kick refused, for a save game.
signal changed

## The once-only lines. A save keeps each by its name, so a member can be renamed only with
## a save that still reads the old one.
enum Once { BRIEFCASE, BOWTIE, VELA, LYRA, SOL, NEAR_HQ, KICK }

## What The Boss says as each thing is fetched.
const BRIEFCASE_LINE := "1... 2... 3... Whew! All the contract papers are here."
const BOWTIE_LINE := "Ugh... I forgot how tight it was. Do I look [money]GOOD[/money], resource?"
## The first time the bus comes to each star system with them, in the order the systems
## open, so the last is the one they boarded in.
const VELA_LINE := "Remember your first day, resource? Look how [money]rich[/money] we... I am now!"
const LYRA_LINE := "Ahh, I remember our time here fondly. Business people paid me well."
const SOL_LINE := (
	"[shake rate=20 level=5]RESOURCE!?[/shake] Why are we still here? I've got a board to "
	+ "meet!"
)
const ARRIVALS: Array[Once] = [Once.VELA, Once.LYRA, Once.SOL]
## Halfway to the spot the HQ is marked at.
const NEAR_HQ_LINE := "It must be somewhere near. I smell my [money]promotion[/money] already!"
## The player pressed their card's kick button.
const KICK_LINE := (
	"WHAT ON [shake rate=20 level=5]EARTH[/shake] ARE YOU DOING? I disabled the airlock. "
	+ "Now [shout]GO![/shout]"
)
## The bus docked where there is nothing to fetch.
const STOP_LINE := "WHY ARE WE STOPPING, RESOURCE?"
const TOW_LINE := (
	"What on [shake rate=20 level=5]EARTH[/shake] is this, [shake rate=20 "
	+ "level=5]RESOURCE[/shake]? Towing costs me money!"
)
const HONK_LINE := "[shout]MY EARS, RESOURCE![/shout] There's no traffic. Why are you honking?"
const WARP_LINE := (
	"Weee! [shake rate=20 level=5]FAST![/shake] Hmm, more of these gates could be good "
	+ "business."
)
const HOT_LINE := "WHY IS IT SO HOT, RESOURCE? Open a window or something!"
const IDLE_LINE := (
	"RESOURCEEE! [shake rate=20 level=5]WAKE UP!![/shake] [shout]TIME TO " + "GO!!![/shout]"
)
## What each once-only line says.
const ONCE_LINES: Dictionary[Once, String] = {
	Once.BRIEFCASE: BRIEFCASE_LINE,
	Once.BOWTIE: BOWTIE_LINE,
	Once.VELA: VELA_LINE,
	Once.LYRA: LYRA_LINE,
	Once.SOL: SOL_LINE,
	Once.NEAR_HQ: NEAR_HQ_LINE,
	Once.KICK: KICK_LINE,
}
## Seconds a line shows once it is said.
const SAY_SECONDS := 6.0
## The chance that a stop that fetches nothing, and a warp, has them say something.
const STOP_CHANCE := 0.5
const WARP_CHANCE := 0.5
## This many honks, each within [constant HONK_GAP] seconds of the last, are too many, and
## they say so at most once in [constant HONK_COOLDOWN] seconds.
const HONKS := 3
const HONK_GAP := 1.5
const HONK_COOLDOWN := 30.0
## Seconds between two complaints about the heat.
const HOT_COOLDOWN := 60.0
## Seconds the bus stands with no course before they tell the player to go, once each time
## it is left standing.
const IDLE_SECONDS := 20.0
## How much of the way to the HQ's spot is left when they smell their promotion.
const NEAR_HQ_SHARE := 0.5

@export var boss_pick_up: BossPickUp
@export var bus: FrameshiftBus
@export var cabin: Cabin
@export var notices: NoticeStack
@export var star_map: StarMap
@export var star_chart: StarChart
@export var transmission_panel: TransmissionPanel
@export var goals: GoalTracker
@export var gate_service: GateService
@export var horn: BusHorn
@export var headquarters_search: HeadquartersSearch
## Its card for The Boss offers the kick they refuse ([BossKick]).
@export var passenger_panel: PassengerPanel

var _rng := RandomNumberGenerator.new()
# The once-only lines said.
var _said: Dictionary[Once, bool] = {}
# The once-only lines waiting their turn.
var _queue: Array[Once] = []
var _kick := BossKick.new()
# The line showing, and whether it is a once-only one.
var _notice: Notice
var _notice_once := false
# The star system the bus was in last frame.
var _system: StarSystem
# Whether the next docking ends a jump, or a tow, so it is no stop the player chose.
var _arriving := false
var _towed_in := false
var _was_towing := false
var _was_hot := false
var _hot_wait := 0.0
var _honks := 0
var _since_honk := INF
var _honk_wait := 0.0
var _idle := 0.0
var _idle_said := false
# How far the bus was from the HQ's spot when it was marked, or 0 before.
var _spot_start := 0.0


func _ready() -> void:
	bus.docked.connect(_on_bus_docked)
	bus.towed.connect(_on_bus_towed)
	goals.goal_completed.connect(_on_goal_completed)
	gate_service.warped.connect(_on_warped)
	horn.honked.connect(_on_honked)
	passenger_panel.boss_kick = _kick
	_kick.refused.connect(_on_kick_refused)


func _process(delta: float) -> void:
	_hot_wait = maxf(_hot_wait - delta, 0.0)
	_honk_wait = maxf(_honk_wait - delta, 0.0)
	_since_honk += delta
	var boss := _get_boss()
	_follow_system(boss != null)
	if not boss:
		return
	var towing := bus.is_towing()
	if towing and not _was_towing:
		_remark(TOW_LINE)
	_was_towing = towing
	var hot := bus.temperature.is_uncomfortable()
	if hot and not _was_hot and _hot_wait <= 0.0 and _remark(HOT_LINE):
		_hot_wait = HOT_COOLDOWN
	_was_hot = hot
	_follow_idle(delta)
	_follow_search()
	if _queue and not (_notice and _notice_once) and _is_free():
		var line: Once = _queue.pop_front()
		_said[line] = true
		_say(ONCE_LINES[line], boss, true)
		changed.emit()


## The once-only lines said, by name, and whether the kick was refused, for a save game.
func to_save() -> Dictionary:
	var said: Array[String] = []
	for line: Once in _said:
		said.append(Once.find_key(line))
	return {"said": said, "kick_refused": _kick.to_save()}


## Puts back what [method to_save] gave: a line said isn't said again, and The Boss's card
## offers no kick once they have refused one. A save from before the lines had names
## kept their text, which still finds the line while it is unchanged.
func load_save(saved: Dictionary) -> void:
	_said.clear()
	for said: Variant in saved.get("said", []):
		var line: Variant = Once.get(String(said), ONCE_LINES.find_key(String(said)))
		if line != null:
			_said[line as Once] = true
	_kick.load_save(bool(saved.get("kick_refused", _said.has(Once.KICK))))


# The Boss on board, or null.
func _get_boss() -> Passenger:
	for passenger: Passenger in cabin.get_passengers():
		if BossPassenger.is_boss(passenger):
			return passenger
	return null


# Whether The Boss can talk now: nobody else does, and the player has the bus.
func _is_free() -> bool:
	return not (transmission_panel.is_open() or star_chart.is_open() or bus.route_locked)


# A once-only [param line] waits its turn, unless it is said or waits already.
func _once(line: Once) -> void:
	if not _said.has(line) and line not in _queue:
		_queue.append(line)


# The Boss says [param line] about how the player drives, unless a once-only line shows or
# waits, or they can't talk. Whether they said it.
func _remark(line: String) -> bool:
	var boss := _get_boss()
	if not boss or (_notice and _notice_once) or _queue or not _is_free():
		return false
	_say(line, boss, false)
	return true


# The line showing goes first, so two never show together.
func _say(line: String, boss: Passenger, once: bool) -> void:
	if _notice:
		_notice.dismiss()
	_notice_once = once
	_notice = notices.say(Transmission.from_passenger(boss), line, SAY_SECONDS)
	_notice.tree_exited.connect(_on_notice_gone.bind(_notice))


func _on_notice_gone(notice: Notice) -> void:
	if _notice == notice:
		_notice = null


# The bus came to another star with The Boss [param on_board]: each star system has its
# line the first time. The docking that follows is no stop.
func _follow_system(on_board: bool) -> void:
	var current := star_map.get_current()
	if current == _system:
		return
	var jumped := _system != null and on_board
	_system = current
	if not jumped:
		return
	_arriving = true
	var index := star_map.get_systems().find(current)
	if index >= 0 and index < ARRIVALS.size():
		_once(ARRIVALS[index])


# Left standing with no course, The Boss tells the player to go, once until it moves again.
func _follow_idle(delta: float) -> void:
	var standing := bus.state in [FrameshiftBus.State.DOCKED, FrameshiftBus.State.HOLDING]
	if not standing or bus.get_route_stops() or bus.get_fuel_tank().is_empty():
		_idle = 0.0
		_idle_said = false
		return
	if _idle_said or cabin.is_stopping() or not _is_free():
		return
	_idle += delta
	if _idle >= IDLE_SECONDS and _remark(IDLE_LINE):
		_idle_said = true


# Halfway from where the bus was when the HQ's spot was marked to the spot.
func _follow_search() -> void:
	if not headquarters_search.is_searching() or _said.has(Once.NEAR_HQ):
		return
	var left := RouteStop.flat(bus.global_position - headquarters_search.get_spot()).length()
	if _spot_start <= 0.0:
		_spot_start = left
	elif left <= _spot_start * NEAR_HQ_SHARE:
		_once(Once.NEAR_HQ)


func _on_goal_completed(goal: Goal) -> void:
	var fetch := goal as FetchGoal
	if fetch and fetch.thing == BossPickUp.BRIEFCASE:
		_once(Once.BRIEFCASE)
	elif fetch and fetch.thing == BossPickUp.BOWTIE:
		_once(Once.BOWTIE)


func _on_bus_towed(_planet: Planet) -> void:
	_towed_in = true


# A stop the player chose, where there is nothing to fetch and no stargate to go through.
func _on_bus_docked(planet: Planet) -> void:
	var chosen := not _arriving and not _towed_in
	_arriving = false
	_towed_in = false
	if not chosen or star_map.is_at_headquarters():
		return
	if planet in [boss_pick_up.briefcase_planet, boss_pick_up.bowtie_planet]:
		return
	var gate := Stargate.find(get_tree(), star_map.get_current())
	if gate and gate.planet == planet:
		return
	if _rng.randf() < STOP_CHANCE:
		_remark(STOP_LINE)


func _on_warped() -> void:
	if _rng.randf() < WARP_CHANCE:
		_remark(WARP_LINE)


func _on_honked() -> void:
	_honks = _honks + 1 if _since_honk <= HONK_GAP else 1
	_since_honk = 0.0
	if _honks >= HONKS and _honk_wait <= 0.0 and _remark(HONK_LINE):
		_honks = 0
		_honk_wait = HONK_COOLDOWN


# Saved at once, so a save before the line is said still knows.
func _on_kick_refused() -> void:
	_once(Once.KICK)
	changed.emit()
