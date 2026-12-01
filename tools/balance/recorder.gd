extends RefCounted
## What a balance run measures: every delivery, how the player's hand was kept busy by
## requests, how full the seats were, and where the credits, research points and rating
## stood over time. `run.gd` feeds it; `tools/balance.py` reads what [method report] gives.

## Seconds between two rows of the time series.
const SAMPLE_SECONDS := 15.0

var deliveries: Array[Dictionary] = []
var series: Array[Dictionary] = []
var upgrades: Array[Dictionary] = []
## What happened since the last dock decision, for a player who decides turn by turn.
var news: Array[String] = []
var holds := 0
var hand_seconds := 0.0
var flight_seconds := 0.0
var docked_seconds := 0.0
var seat_seconds := 0.0
var capacity_seconds := 0.0
## Credits the fuel pumped at docks cost, unrounded.
var fuel_spent := 0.0
var tows := 0
var overheats := 0
## When each tow and overheat came, in seconds.
var tow_times: Array[float] = []
var overheat_times: Array[float] = []
## When each rock knocked the bus, and each stretch it spent among rocks: [enter, leave].
var bump_times: Array[float] = []
var rock_stretches: Array[Array] = []
var rock_seconds := 0.0
## Times the bus left a planet on a quick stop.
var quick_stops := 0
var kicks := 0
var docks := 0
## Dock decisions made, and over them how many waited there and how many seats left empty.
var lines := 0
var line_total := 0
var empty_lines := 0
var free_seats_total := 0
var requests := 0
var request_seconds := 0.0
var worst_request := 0.0
var earned := 0
var spent_on_research := 0
## The run's two goals: this many delivered, and this recent rating. The run sets them.
var deliveries_goal := 0
var rating_goal := 0.0
## When each goal was first met, and when both first held at once, in seconds, or -1.
var deliveries_goal_at := -1.0
var rating_goal_at := -1.0
var both_goals_at := -1.0
## Every star system the bus jumped to: its name, when it arrived, and when all its goals
## first held at once, in seconds, or -1.
var systems: Array[Dictionary] = []

var _rides: Dictionary[Passenger, Dictionary] = {}
var _open_since: Dictionary[Passenger, float] = {}
var _until_sample := 0.0
var _time := 0.0


## [param passenger] took a seat with [param aboard] on board, them included.
func board(passenger: Passenger, aboard: int) -> void:
	_rides[passenger] = {"at": _time, "aboard": aboard, "stops": 0, "requests": 0}


## The bus docked at [param planet]: everyone on board who isn't getting off there has one
## more stop behind them.
func dock(planet: Planet, passengers: Array[Passenger]) -> void:
	docks += 1
	for passenger: Passenger in passengers:
		if passenger.destination != planet and _rides.has(passenger):
			_rides[passenger]["stops"] += 1


## [param dropped] says they were dropped off in flight (Express service).
func deliver(passenger: Passenger, payout: int, ledger: Ledger, dropped := false) -> void:
	var ride: Dictionary = _rides.get(passenger, {"at": _time, "aboard": 0, "stops": 0})
	_rides.erase(passenger)
	_open_since.erase(passenger)
	earned += payout
	var row := {
		"t": snappedf(_time, 0.1),
		"type": passenger.type.display_name,
		"race": Race.Type.find_key(passenger.race),
		"to": passenger.destination.display_name if passenger.destination else "",
		"fare": snappedf(passenger.fare, 0.1),
		"payout": payout,
		"happiness": snappedf(passenger.happiness, 0.1),
		"stars": passenger.get_rating(),
		"ride": snappedf(_time - float(ride["at"]), 0.1),
		"trip": snappedf(passenger.ride.trip_seconds, 0.1),
		"expected": snappedf(passenger.ride.expected_seconds, 0.1),
		"stops": ride["stops"],
		"aboard": ride["aboard"],
		"requests": ride.get("requests", 0),
		"quest_done": passenger.quest_bonus > 0.0,
		"returning": passenger.returning,
		"towed": ride.get("towed", false),
		"dropped": dropped,
	}
	deliveries.append(row)
	news.append(
		(
			"%s (%s) got off at %s: %d stars, paid %d of a %d fare"
			% [passenger.name, row["type"], row["to"], row["stars"], payout, roundi(passenger.fare)]
		)
	)
	var rated := ledger.get_recent_rating() >= rating_goal
	if deliveries_goal_at < 0.0 and deliveries.size() >= deliveries_goal:
		deliveries_goal_at = _time
	if rating_goal_at < 0.0 and rated:
		rating_goal_at = _time
	if both_goals_at < 0.0 and rated and deliveries.size() >= deliveries_goal:
		both_goals_at = _time


## The bus has jumped to the star system [param system_name].
func arrive(system_name: String) -> void:
	systems.append({"name": system_name, "arrived": snappedf(_time, 0.1), "goals_at": -1.0})


## Every frame: notes when all the goals of the system jumped to last first hold.
func check_goals(goals: GoalTracker) -> void:
	if systems.is_empty() or systems[-1]["goals_at"] >= 0.0 or goals.frozen:
		return
	if goals.are_all_met():
		systems[-1]["goals_at"] = snappedf(_time, 0.1)


## A rock knocked the bus.
func bump() -> void:
	bump_times.append(snappedf(_time, 0.1))


## Every frame: whether the bus is among an asteroid field's rocks.
func rocks(delta: float, in_rocks: bool) -> void:
	var inside: bool = not rock_stretches.is_empty() and rock_stretches[-1][1] < 0.0
	if in_rocks and not inside:
		rock_stretches.append([snappedf(_time, 0.1), -1.0])
	elif inside:
		rock_stretches[-1][1] = -1.0 if in_rocks else snappedf(_time, 0.1)
	if in_rocks:
		rock_seconds += delta


## The bus ran out of fuel and is towed: everyone on board has a tow in their ride.
func tow() -> void:
	tows += 1
	tow_times.append(snappedf(_time, 0.1))
	for ride: Dictionary in _rides.values():
		ride["towed"] = true


## The bus overheated.
func overheat() -> void:
	overheats += 1
	overheat_times.append(snappedf(_time, 0.1))


func research(upgrade: Upgrade) -> void:
	spent_on_research += upgrade.credits
	upgrades.append({"t": snappedf(_time, 0.1), "title": upgrade.title, "tier": upgrade.tier})


## Runs [param delta] seconds: the requests open on board, the seats taken, and a row of
## the time series when one is due.
func tick(delta: float, bus: FrameshiftBus, cabin: Cabin, ledger: Ledger) -> void:
	_time += delta
	var passengers := cabin.get_passengers()
	if bus.state == FrameshiftBus.State.FLYING:
		flight_seconds += delta
		seat_seconds += passengers.size() * delta
		capacity_seconds += cabin.seats * delta
	elif bus.is_at_planet():
		docked_seconds += delta
	for passenger: Passenger in passengers:
		if passenger.request and not _open_since.has(passenger):
			_open_since[passenger] = _time
			requests += 1
			if _rides.has(passenger):
				_rides[passenger]["requests"] += 1
		elif not passenger.request and _open_since.has(passenger):
			var waited := _time - _open_since[passenger]
			request_seconds += waited
			worst_request = maxf(worst_request, waited)
			_open_since.erase(passenger)
	_until_sample -= delta
	if _until_sample <= 0.0:
		_until_sample += SAMPLE_SECONDS
		(
			series
			. append(
				{
					"t": snappedf(_time, 0.1),
					"credits": ledger.credits,
					"points": ledger.get_research(),
					"recent": snappedf(ledger.get_recent_rating(), 0.01),
					"average": snappedf(ledger.get_average_rating(), 0.01),
					"delivered": deliveries.size(),
					"upgrades": upgrades.size(),
					"aboard": passengers.size(),
					"seats": cabin.seats,
				}
			)
		)


## Everything measured, as plain data.
func report(ledger: Ledger) -> Dictionary:
	return {
		"seconds": snappedf(_time, 0.1),
		"credits": ledger.credits,
		"points": ledger.get_research(),
		"earned": earned,
		"spent_on_research": spent_on_research,
		"fuel_credits": roundi(fuel_spent),
		"average_rating": snappedf(ledger.get_average_rating(), 0.001),
		"recent_rating": snappedf(ledger.get_recent_rating(), 0.001),
		"holds": holds,
		"hand_seconds": snappedf(hand_seconds, 0.1),
		"flight_seconds": snappedf(flight_seconds, 0.1),
		"docked_seconds": snappedf(docked_seconds, 0.1),
		"seat_seconds": snappedf(seat_seconds, 0.1),
		"capacity_seconds": snappedf(capacity_seconds, 0.1),
		"requests": requests,
		"request_seconds": snappedf(request_seconds, 0.1),
		"worst_request": snappedf(worst_request, 0.1),
		"tows": tows,
		"overheats": overheats,
		"tow_times": tow_times,
		"bump_times": bump_times,
		"rock_stretches": rock_stretches,
		"rock_seconds": snappedf(rock_seconds, 0.1),
		"overheat_times": overheat_times,
		"quick_stops": quick_stops,
		"departures": lines,
		"kicks": kicks,
		"docks": docks,
		"waiting_at_dock": snappedf(line_total / maxf(lines, 1.0), 0.01),
		"empty_docks": snappedf(empty_lines / maxf(lines, 1.0), 0.001),
		"empty_seats_leaving": snappedf(free_seats_total / maxf(lines, 1.0), 0.01),
		"points_earned": deliveries.size(),
		"deliveries_goal_at": snappedf(deliveries_goal_at, 0.1),
		"rating_goal_at": snappedf(rating_goal_at, 0.1),
		"both_goals_at": snappedf(both_goals_at, 0.1),
		"systems": systems,
		"rating_goal": rating_goal,
		"deliveries": deliveries,
		"upgrades": upgrades,
		"series": series,
	}
