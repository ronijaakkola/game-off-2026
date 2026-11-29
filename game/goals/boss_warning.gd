class_name BossWarning
extends Node
## The Boss watching the player's work: a recent rating under [constant MIN_RATING] stars,
## once [constant RATED_RIDES] rides are rated, or credits under 0. Either held for
## [constant GRACE_SECONDS] seconds of play, The Boss calls with a warning, without saying
## how long the player has. Still so [constant DEADLINE_SECONDS] seconds of play after the
## warning closes, The Boss calls again and fires the player, whose answers restart the
## level or leave for the main menu, where the level is lost as restarting it would lose it
## ([method Campaign.forfeit]). Put right in time, a notice says The Boss is off their back.
## Each reason keeps its own count, and only one call rings at a time, with nobody else on
## the line. Nothing counts before the run proper starts, through a jump, or once The Boss's
## pick-up is under way.

## Why The Boss calls.
enum Reason { RATING, CREDITS }

## Below this recent rating the player is in trouble.
const MIN_RATING := 2.0
## How many rides must be rated before the rating counts, so one bad first ride doesn't.
const RATED_RIDES := 5
## Seconds of play in trouble before The Boss calls with the warning.
const GRACE_SECONDS := 8.0
## Seconds of play after the warning closes before The Boss calls again and fires the player.
const DEADLINE_SECONDS := 60.0
## Seconds of play the warning's call notice shows, unanswered, before it opens by itself.
const ANSWER_SECONDS := 10.0
## Seconds the notice that The Boss is off the player's back shows.
const RECOVERED_SECONDS := 5.0
const DEBUG_GROUP := "Calls"
## The debug panel's buttons, with the other resource buttons, that put the player in trouble.
const DEBUG_RATING_TEXT := "Rating to 1 star"
const DEBUG_CREDITS_TEXT := "Credits to -100"
const DEBUG_CREDITS := -100
const MAIN_MENU_SCENE := "res://ui/main_menu/main_menu.tscn"

const WARNINGS: Dictionary[Reason, String] = {
	Reason.RATING:
	(
		"Do you know what our passengers are saying about us, resource? Nothing I can "
		+ "repeat. \n\nYour rating is a [shout]disgrace[/shout] to [color=#FF0000]Redshift "
		+ "Transit[/color]. Fix it. [shout]Fast.[/shout] Or else..."
	),
	Reason.CREDITS:
	(
		"Why is my accountant crying, resource? Our money is in the "
		+ "[color=#FF0000]red[/color], and this company is going [shout]bankrupt[/shout] "
		+ "because of you. Get that [money]money[/money] back, before I decide you cost more "
		+ "than you earn."
	),
}
const FIRINGS: Dictionary[Reason, String] = {
	Reason.RATING:
	(
		"I warned you. Our passengers would rather get sucked into a black hole than ride "
		+ "with you. Hand in your keys, resource. You're... \n\n[shout]FIRED!!![/shout]"
	),
	Reason.CREDITS:
	(
		"I warned you. [color=#FF0000]Redshift Transit[/color] is not a charity, and you are "
		+ "not on its payroll anymore. Hand in your keys, resource. You're... "
		+ "\n\n[shout]FIRED!!![/shout]"
	),
}
const UNANSWERED_OPENING := "When I call, you [shout]pick[/shout] up. "
## What the player answers the warning.
const WARNING_ANSWER := "Sorry boss, trying my best!"
const RESTART_ANSWER := "Restart level"
const MAIN_MENU_ANSWER := "Main menu"
## The firing's answers have the pause menu's icons for the same, as they leave the game.
const RESTART_ICON := preload("res://ui/icons/rotate_ccw.svg")
const MAIN_MENU_ICON := preload("res://ui/icons/house.svg")
const RECOVERED := "The Boss is off your back. For now. Whew!"
## Why the player was fired, under what The Boss says: the recent rating, or the credits.
const FIRED_REASONS: Dictionary[Reason, String] = {
	Reason.RATING: "You were fired because your rating was too low (%.1f).",
	Reason.CREDITS: "You were fired for going bankrupt (%d $).",
}

@export var notices: NoticeStack
@export var transmission_panel: TransmissionPanel
## Holds its calls while The Boss calls, and nobody else may be on the line.
@export var quest_giver: QuestGiver
@export var boss_call: GoalsMetCall
@export var arrival_call: FirstShiftCall
@export var mechanic: MechanicCall
@export var cabin: Cabin
@export var system_jump: SystemJump
## Nothing counts once it is under way.
@export var boss_pick_up: BossPickUp
## Says which level a firing restarts or loses.
@export var star_map: StarMap
## Saves nothing once the player is fired.
@export var saver: GameSaver

## The player's credits and ratings. The parent sets it.
var ledger: Ledger
## Whether The Boss watches at all. A balance run (`tools/balance.py`) turns it off.
var watches := true

var _started := false
var _fired := false
# The reason The Boss's call rings or is open for, or -1.
var _calling := -1
var _notice: Notice
var _ringing_seconds := 0.0
# Per reason: seconds of play in trouble before the warning, and seconds since the warning
# closed, or -1 while not warned.
var _trouble_seconds: Dictionary[Reason, float] = {Reason.RATING: 0.0, Reason.CREDITS: 0.0}
var _warned_seconds: Dictionary[Reason, float] = {Reason.RATING: -1.0, Reason.CREDITS: -1.0}


func _ready() -> void:
	DebugPanel.add_button("Boss warning", _warn.bind(Reason.CREDITS), self, DEBUG_GROUP)
	DebugPanel.add_button("Boss fires you", _fire.bind(Reason.CREDITS), self, DEBUG_GROUP)
	var resources := ResearchLab.DEBUG_RESOURCES_GROUP
	DebugPanel.add_button(DEBUG_RATING_TEXT, _debug_rate_one_star, self, resources)
	DebugPanel.add_button(DEBUG_CREDITS_TEXT, _debug_set_credits, self, resources)


func _process(delta: float) -> void:
	_count_ringing(delta)
	if not _is_watching():
		return
	for reason: Reason in Reason.values():
		if not _is_in_trouble(reason):
			_put_right(reason)
		elif _warned_seconds[reason] >= 0.0:
			_warned_seconds[reason] += delta
			if _warned_seconds[reason] >= DEADLINE_SECONDS and _is_line_free():
				_fire(reason)
				return
		else:
			_trouble_seconds[reason] += delta
			if _trouble_seconds[reason] >= GRACE_SECONDS and _is_line_free():
				_warn(reason)


## Starts watching, once the run proper starts.
func start() -> void:
	_started = true


## Whether The Boss's warning or firing rings or is open.
func is_calling() -> bool:
	return _calling >= 0


## Whether the player is in trouble for [param reason] right now.
func _is_in_trouble(reason: Reason) -> bool:
	if reason == Reason.CREDITS:
		return ledger.credits < 0
	return ledger.get_rating_count() >= RATED_RIDES and ledger.get_recent_rating() < MIN_RATING


func _is_watching() -> bool:
	if not watches or not _started or _fired or ledger == null:
		return false
	if system_jump.is_jumping():
		return false
	return not (boss_pick_up and boss_pick_up.is_under_way())


# Whether The Boss can call now: nobody else rings or talks, and no stop is under way.
func _is_line_free() -> bool:
	if is_calling() or transmission_panel.is_open() or cabin.is_stopping():
		return false
	if quest_giver.is_calling() or boss_call.is_ringing() or arrival_call.is_ringing():
		return false
	return not (mechanic and mechanic.is_calling())


# Out of trouble for [param reason]: the counts start over, and a warning still ringing
# goes, or one already given is answered with a notice that The Boss is off their back.
func _put_right(reason: Reason) -> void:
	_trouble_seconds[reason] = 0.0
	if _calling == reason and _notice:
		_notice.dismiss()
		_notice = null
		_ringing_seconds = 0.0
		_end_call()
	if _warned_seconds[reason] >= 0.0:
		_warned_seconds[reason] = -1.0
		notices.push(RECOVERED, Notice.Kind.INFO, false, RECOVERED_SECONDS)


# The warning's call notice, unanswered while it shows, opens by itself in time.
func _count_ringing(delta: float) -> void:
	if not _notice:
		return
	if _notice.is_visible_in_tree():
		_ringing_seconds += delta
	if _ringing_seconds >= ANSWER_SECONDS:
		_notice.dismiss()
		_open_warning(UNANSWERED_OPENING)


# The Boss calls with the warning for [param reason].
func _warn(reason: Reason) -> void:
	if is_calling():
		return
	_calling = reason
	quest_giver.hold(self)
	_ringing_seconds = 0.0
	_notice = notices.announce_transmission(_boss())
	_notice.action_pressed.connect(_open_warning.bind(""))


# The warning opens, answered or by itself with [param opening]. Once it closes, the
# player has [constant DEADLINE_SECONDS] seconds of play to put it right.
func _open_warning(opening: String) -> void:
	_notice = null
	# A notice dismissed as the player put it right can still be pressed as it leaves.
	if not is_calling():
		return
	var reason := _calling as Reason
	var call := _boss()
	call.text = opening + WARNINGS[reason]
	call.mood = Passenger.Mood.FURIOUS
	call.accept_text = WARNING_ANSWER
	transmission_panel.open(call)
	await transmission_panel.answered
	_end_call()
	_warned_seconds[reason] = 0.0


# The Boss fires the player for [param reason], at once, with no call notice. The answers
# restart the level or go to the main menu; either way the run in this level is over.
func _fire(reason: Reason) -> void:
	if is_calling() or _fired:
		return
	_fired = true
	_calling = reason
	quest_giver.hold(self)
	if saver:
		saver.holding = true
	var call := _boss()
	call.text = FIRINGS[reason]
	call.mood = Passenger.Mood.FURIOUS
	call.accept_text = RESTART_ANSWER
	call.decline_text = MAIN_MENU_ANSWER
	call.quest = fired_reason(reason, ledger)
	call.quest_flag = false
	call.accept_icon = RESTART_ICON
	call.decline_icon = MAIN_MENU_ICON
	transmission_panel.open(call)
	var restarts: bool = await transmission_panel.answered
	var level := _level()
	if restarts:
		Campaign.restart(level)
	else:
		Campaign.forfeit(level)
		SceneFlow.go_to(MAIN_MENU_SCENE)


## Why the player was fired for [param reason], with how [param ledger] stands: empty
## without one, as from the debug panel before the run starts.
static func fired_reason(reason: Reason, ledger: Ledger) -> String:
	if ledger == null:
		return ""
	if reason == Reason.RATING:
		return FIRED_REASONS[reason] % ledger.get_recent_rating()
	return FIRED_REASONS[reason] % ledger.credits


func _end_call() -> void:
	_calling = -1
	quest_giver.release(self)


# The level the game is in, as the pause menu finds it.
func _level() -> Level:
	var level := Campaign.find(String(star_map.get_furthest().name)) if star_map else null
	if level == null:
		level = Campaign.get_in_progress()
	return level if level else Campaign.LEVELS[0]


# Every recent rating becomes 1 star, as if the last rides all went that badly. With the
# Bottomless complaints box none of them counts.
func _debug_rate_one_star() -> void:
	if ledger:
		for ride: int in Ledger.RECENT_RATINGS:
			ledger.rate(1.0)


func _debug_set_credits() -> void:
	if ledger:
		ledger.credits = DEBUG_CREDITS


func _boss() -> Transmission:
	var call := Transmission.from_boss()
	call.caller_name = GoalsMetCall.CALLER
	return call
