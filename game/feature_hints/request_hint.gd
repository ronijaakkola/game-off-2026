class_name RequestHint
extends Node
## Teaches one need with its feature hint ([member hint]), and holds requests for it back
## until then: nobody on board asks for [member need], or for anything at all with
## [member holds_all], until the player has delivered [member deliveries] passengers after
## the tutorial, a count the save keeps ([method to_save]). Then, the first time the bus
## flies with at least [member flight_left] seconds still to go to its next planet, someone
## on board asks for [member need] and the hint pauses the game beside their serve button,
## once they have called out for it ([constant CALL_SECONDS]). A short hop never carries
## it, so the player isn't shown the request just as the station serves it for them. A run
## that has taught it already, or shows no hints ([method FeatureHints.has_taught]), holds
## nothing back, and nor does any system after the first: a run there, loaded or jumped
## to, has the need unlocked, and the hint waits for the next run to reach it in the first.

## How many times as long what is left of each held passenger's waits for their requests
## becomes while held: long past any ride, so their timers barely move, and they pick up
## about where they were once let go.
const HOLD_SCALE := 1000.0
## Seconds from the serve button showing to the hint, so the passenger's call-out, which
## the pause would cut off, is heard first. Under [constant Passenger.REQUEST_LEEWAY], so
## their happiness hasn't started to fall.
const CALL_SECONDS := 0.8

@export var hints: FeatureHints
@export var cabin: Cabin
## Whose flight decides when the request comes.
@export var bus: FrameshiftBus
## Where the serve buttons are.
@export var passenger_panel: PassengerPanel
## Which system the bus works in: past the first, the need is unlocked.
@export var star_map: StarMap
## Nothing it does counts while it runs: its passenger asks for nothing anyway.
@export var tutorial: Tutorial
## The feature hint it offers, one of [constant FeatureHints.HINTS].
@export var hint := &"requests"
## What the first request it shows asks for.
@export var need: Need
## Whether every need waits for the hint, not only [member need].
@export var holds_all := false
## How many passengers the player delivers after the tutorial before anyone asks for
## [member need].
@export var deliveries := 2
## The least time, in seconds, the bus must still have to fly to its next planet for the
## request to come, so the player has time to serve it before the station does.
@export_range(0.0, 60.0, 0.5) var flight_left := 6.0

var _delivered := 0
# Whoever on board it holds back, until it lets go.
var _held: Array[Passenger] = []
# Whether it has looked at who was on board as the scene started, as a continued run's.
var _started := false
# Who it asked for [member need], once it has.
var _asker: Passenger
# Whether the hint has been offered, and only its closing is left to wait for.
var _offered := false
# How long the serve button the hint would point at has shown.
var _shown_for := 0.0


func _ready() -> void:
	hints.set_debug_target(hint, _serve_button)
	cabin.boarded.connect(_hold)
	cabin.delivered.connect(_on_delivered)


func _process(delta: float) -> void:
	if not _started:
		_started = true
		for passenger: Passenger in cabin.get_passengers():
			_hold(passenger)
	if hints.has_taught(hint) or (_is_past_first_system() and not _offered):
		_let_go()
		set_process(false)
		return
	if _offered or _is_holding():
		return
	if not _asker or _asker not in cabin.get_passengers() or _asker.request != need:
		_asker = null
		_shown_for = 0.0
		_ask()
		return
	var button := _serve_button()
	_shown_for = _shown_for + delta if button else 0.0
	if _shown_for >= CALL_SECONDS and hints.offer(hint, button):
		# Whoever boards before the hint closes is held until it does.
		_offered = true


## How many passengers have been delivered towards the hint, for a save game.
func to_save() -> Dictionary:
	return {"delivered": _delivered}


## Puts back what [method to_save] gave.
func load_save(saved: Dictionary) -> void:
	_delivered = int(saved.get("delivered", _delivered))


# Whether requests wait still: the hint hasn't been taught and too few have been delivered.
func _is_holding() -> bool:
	return _delivered < deliveries and not hints.has_taught(hint)


func _is_past_first_system() -> bool:
	return star_map.get_systems().find(star_map.get_current()) > 0


# Once the bus has far enough to fly, lets everyone go and has someone ask for the need.
func _ask() -> void:
	if bus.state != FrameshiftBus.State.FLYING or bus.is_docking():
		return
	if bus.estimate_time_to_next_planet() < flight_left:
		return
	var on_board := cabin.get_passengers()
	var open := on_board.filter(func(p: Passenger) -> bool: return p.request != null).size()
	if open >= cabin.get_request_limit():
		return
	for passenger: Passenger in on_board:
		if passenger.request or passenger.served or need not in passenger.type.needs:
			continue
		# Let go first: asking leaves the need's wait as it is, and serving sets it afresh.
		_let_go()
		passenger.ask_for(need)
		_asker = passenger
		return


func _hold(passenger: Passenger) -> void:
	if tutorial.is_running() or hints.has_taught(hint) or _is_past_first_system():
		return
	if passenger in _held:
		return
	passenger.delay_requests(HOLD_SCALE, null if holds_all else need)
	_held.append(passenger)


func _on_delivered(_passenger: Passenger, _payout: int) -> void:
	if not tutorial.is_running():
		_delivered += 1


# Whoever it held and is still on board waits for their requests as before.
func _let_go() -> void:
	var on_board := cabin.get_passengers()
	for passenger: Passenger in _held:
		if passenger in on_board:
			passenger.delay_requests(1.0 / HOLD_SCALE, null if holds_all else need)
	_held.clear()


# The serve button of whoever it asked for the need, once their card shows it.
func _serve_button() -> Control:
	var asker := _asker
	if not asker:
		# The debug panel's button, before anyone has been asked: anyone asking for it.
		for passenger: Passenger in cabin.get_passengers():
			if passenger.request == need:
				asker = passenger
	var card := passenger_panel.get_card(asker) if asker else null
	if card and card.get_serve_button().is_visible_in_tree():
		return card.get_serve_button()
	return null
