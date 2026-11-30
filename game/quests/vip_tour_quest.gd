class_name VipTourQuest
extends Quest
## A quest from a [Vip], who calls from a planet ([VipCalls]): pick them up there and take
## them to every stop of their [Tour] in order ([VipTourGoal]). Whoever offers it makes the
## passenger first, with their tour and where they wait as their origin.

const KIND := "vip_tour"
## What it pays on top of their fare.
const REWARD_CREDITS := 900
const REWARD_RESEARCH := 10
## What a VIP says as they call, by their title, with titles that share a line joined by
## ", ". {pick_up} becomes the planet they wait at and {stops} their stops in order
## ("Giant, Ember and Moon"). A title with none here, as a [CustomVip]'s own may be, has
## one of [constant LINES].
const TITLE_LINES: Dictionary[String, String] = {
	"Sir":
	(
		"Good day, driver. I'm waiting on {pick_up}, and {stops} are"
		+ " waiting for me. In that order, thank you."
	),
	"Dame":
	(
		"They've made me a Dame, darling, and the whole system must hear"
		+ " it. Collect me at {pick_up}, then {stops}."
	),
	"Lord, Lady":
	(
		"My golden space yacht broke down. Fetch me from {pick_up}, then"
		+ " {stops}, in that order. And keep the seats clean."
	),
	"Baron, Baroness":
	(
		"I own a small moon, and I don't like to wait. Collect me at"
		+ " {pick_up} and take me to {stops}. In order."
	),
	"Count, Countess":
	(
		"I count every second, driver. Collect me at {pick_up},"
		+ " then {stops}, and I shall be counting."
	),
	"Duke, Duchess":
	(
		"My estate on {pick_up} bores me. Take me to {stops}, in that"
		+ " order, and try not to be dull about it."
	),
	"Marquis":
	"A Marquis never waits, which is why I'm calling now. {pick_up}, then {stops}. Chop chop.",
	"Viscount":
	(
		"Nobody knows what a Viscount does, and I'd like to keep it that way."
		+ " Pick me up quietly at {pick_up}, then {stops}."
	),
	"Prince, Princess":
	(
		"Royal decree! The bus shall collect me at {pick_up} and take me to"
		+ " {stops}, in that order. Also, snacks, please."
	),
	"Monsieur":
	(
		"Bonjour, little bus! I am on {pick_up}, and tonight I am seen"
		+ " on {stops}. In that order, s'il vous plaît."
	),
	"Icon":
	(
		"You know me. Everyone knows me. Pick me up on {pick_up},"
		+ " then {stops}. Wave if you see a camera."
	),
	"Mogul, Magnate":
	(
		"Time is money and I have plenty of both. {pick_up}, then"
		+ " {stops}, in that order. [money]I tip well[/money]."
	),
	"Ambassador":
	(
		"State visits, driver: {stops}, in exactly that order, or"
		+ " there's a diplomatic incident. I'm on {pick_up}."
	),
	"Senator":
	(
		"Campaign season! Fetch me from {pick_up} and take me to {stops}."
		+ " Every vote counts, and so does every minute."
	),
	"Chancellor":
	(
		"The budget is late and so am I. Collect me at {pick_up}, then"
		+ " {stops}. In order, please, I'm being audited."
	),
	"Admiral":
	(
		"My battlecruiser is in for repairs, so you'll do. Report to"
		+ " {pick_up}, then set course for {stops}. In that order."
	),
	"Professor":
	(
		"My students are waiting on {stops}, in that order. Collect me"
		+ " at {pick_up}. I am never late to class."
	),
	"Doctor":
	(
		"House calls on {stops}, in that order. Collect me on {pick_up},"
		+ " and hurry. It's not contagious. Probably."
	),
	"Judge":
	(
		"Order! Collect me at {pick_up}, then {stops}, in that order."
		+ " The court will be watching the clock."
	),
	"Influencer":
	(
		"Hiii! I'm live on {pick_up} and my followers want me on {stops}."
		+ " In that order! Don't make me unfollow you."
	),
	"Superstar":
	(
		"The tour's sold out: {stops}, in that order. I'm backstage on"
		+ " {pick_up}. Don't be late, the crowd hates it."
	),
	"Celebrity":
	(
		"Yes, it's really me. No autographs. Pick me up on {pick_up}"
		+ " and take me to {stops}, in that order."
	),
	"President":
	(
		"This is the President. Not of anything big, but still. Collect me"
		+ " at {pick_up}, then {stops}, in that order."
	),
}
## What a VIP whose title has no line in [constant TITLE_LINES] says as they call.
const LINES: Array[String] = [
	"Darling! I'm stuck on {pick_up} and I simply must be seen on {stops}. In that order, please.",
	(
		"You're the bus everyone talks about? Fetch me from {pick_up}. Then {stops}, and don't mix"
		+ " them up."
	),
	(
		"My driver quit. Again. Collect me at {pick_up}, then it's {stops}. In that order, I have a"
		+ " schedule."
	),
	"I'm on {pick_up} and my fans are on {stops}. In exactly that order. [money]I tip well[/money].",
]

## Seconds they wait to be picked up once the player accepts. Whoever offers the quest
## sets it before the transmission opens.
var pick_up_seconds := 0.0

## What they say as they call in place of their title's line, as a [CustomVip]'s
## text. [code]{pick_up}[/code] and [code]{stops}[/code] name the planets.
var custom_text := ""

var _line := ""


func plan(
	who: Passenger,
	_bus: FrameshiftBus,
	_planets: Array[Planet],
	_waiting: WaitingPassengers,
	rng: RandomNumberGenerator
) -> bool:
	if not who.tour or not who.origin:
		return false
	passenger = who
	reward_credits = REWARD_CREDITS
	reward_research = REWARD_RESEARCH
	_line = get_title_line(who.name.get_slice(" ", 0))
	if not _line:
		_line = LINES[rng.randi_range(0, LINES.size() - 1)]
	return true


func restore(saved: Dictionary, who: Passenger, _planets: Dictionary[String, Planet]) -> bool:
	if not who.tour:
		return false
	passenger = who
	goal = VipTourGoal.new(who, who.origin if who.origin else who.destination)
	(goal as VipTourGoal).boarded = true
	load_save(saved)
	return true


## The line in [constant TITLE_LINES] for [param title], or empty with none.
static func get_title_line(title: String) -> String:
	for titles: String in TITLE_LINES:
		if title in titles.split(", "):
			return TITLE_LINES[titles]
	return ""


func get_kind() -> String:
	return KIND


func get_ask() -> String:
	if _is_boarded():
		return "Take to"
	if goal and not goal.is_active():
		return "Pick up at"
	var left := (goal as VipTourGoal).seconds_left if goal else pick_up_seconds
	return "Pick up in %s at" % Vip.format_time(left)


func get_planet() -> Planet:
	if not passenger:
		return null
	return passenger.destination if _is_boarded() else passenger.origin


func get_transmission() -> Transmission:
	var transmission := super()
	var names: Array[String] = []
	for stop: Planet in passenger.tour.stops:
		names.append(stop.display_name)
	var last: String = names.pop_back()
	var pick_up := passenger.origin.display_name
	var stops := ", ".join(names) + " and " + last
	var text := custom_text if custom_text else _line
	transmission.text = text.format({"pick_up": pick_up, "stops": stops})
	transmission.destination = null
	transmission.quest = get_ask()
	transmission.quest_planet = passenger.origin
	transmission.quest_stops = passenger.tour.stops
	return transmission


func accept() -> void:
	goal = VipTourGoal.new(passenger, passenger.origin)
	(goal as VipTourGoal).seconds_left = pick_up_seconds


func _is_boarded() -> bool:
	return goal != null and (goal as VipTourGoal).boarded
