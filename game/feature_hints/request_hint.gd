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
## While the hint shows, the game paused, the asker's card still works, so the player can
## serve them there and then: a held button serves at the cabin's [member Cabin.hand_rate],
## and the drink's game feeds them as it always does. The hint has no Got it button: it
## closes once they are served. It runs through the pause for that, and does nothing else
## while paused.
## The debug panel's Tutorials card has a button ([member debug_text]) that runs the lesson
## again: the next time the bus flies far enough, someone asks for [member need] and the hint
## shows, however it was taught, wherever the bus is and whatever has been delivered.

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
## The debug panel's button that runs the lesson again.
@export var debug_text := "Snack lesson"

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
# The asker's card, while it works through the hint's pause.
var _awake_card: PassengerCard
# Whether the debug panel runs the lesson again, until the hint has shown and closed.
var _again := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hints.set_debug_target(hint, _serve_button)
	cabin.boarded.connect(_hold)
	cabin.delivered.connect(_on_delivered)
	DebugPanel.add_button(debug_text, _debug_run_again, self, FeatureHints.DEBUG_GROUP)


func _process(delta: float) -> void:
	if not _started:
		_started = true
		for passenger: Passenger in cabin.get_passengers():
			_hold(passenger)
	_wake_card()
	if get_tree().paused:
		if _awake_card:
			_serve_on_hint(delta)
		elif _offered and hints.is_showing(hint):
			# No one left to serve, so the hint never closes by itself.
			hints.finish(hint)
		return
	if _again and _offered and not hints.is_taken(hint):
		_again = false
	if not _again and (hints.has_taught(hint) or (_is_past_first_system() and not _offered)):
		_let_go()
		set_process(false)
		return
	if _offered or (_is_holding() and not _again):
		return
	if not _asker or _asker not in cabin.get_passengers() or _asker.request != need:
		_asker = null
		_shown_for = 0.0
		_ask()
		return
	var button := _serve_button()
	_shown_for = _shown_for + delta if button else 0.0
	if _shown_for >= CALL_SECONDS and hints.offer(hint, button, _again):
		# Whoever boards before the hint closes is held until it does.
		_offered = true


## How many passengers have been delivered towards the hint, for a save game.
func to_save() -> Dictionary:
	return {"delivered": _delivered}


## Puts back what [method to_save] gave.
func load_save(saved: Dictionary) -> void:
	_delivered = int(saved.get("delivered", _delivered))


# The debug panel's lesson: someone asks for the need on the next flight long enough, and
# the hint shows again.
func _debug_run_again() -> void:
	_again = true
	_offered = false
	_asker = null
	_shown_for = 0.0
	set_process(true)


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


# While the hint shows, the asker's card works through the pause, and only then.
func _wake_card() -> void:
	var card: PassengerCard = null
	if _offered and hints.is_showing(hint) and _asker in cabin.get_passengers():
		card = passenger_panel.get_card(_asker)
	if card == _awake_card:
		return
	if is_instance_valid(_awake_card):
		_awake_card.process_mode = Node.PROCESS_MODE_INHERIT
	_awake_card = card
	if card:
		card.process_mode = Node.PROCESS_MODE_ALWAYS


# The player serves the asker on the hint, the game paused: by hand while the button is
# held, as the cabin would. Served, the hint closes.
func _serve_on_hint(delta: float) -> void:
	if _asker.request == need and (_awake_card.get_serve_button() as ServeButton).is_held():
		_asker.feed(cabin.hand_rate * delta, cabin.portion)
	if _asker.request != need:
		hints.finish(hint)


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
