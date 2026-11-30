class_name PassengerSave
extends RefCounted
## A [Passenger] as a save game keeps them ([GameSaver]): who they are and how their ride
## stands, their planets by name and their type by its resource path. What they were doing
## isn't kept: they start a new idle line, and a request open or on hold is put back on
## hold, as at a stop ([method Passenger.load_ride_state]).


## [param passenger] for a save game ([method from_save]).
static func to_save(passenger: Passenger) -> Dictionary:
	var ride := passenger.ride
	var saved := {
		"type": passenger.type.resource_path,
		"name": passenger.name,
		"origin": String(passenger.origin.name) if passenger.origin else "",
		"destination": String(passenger.destination.name) if passenger.destination else "",
		"fare": passenger.fare,
		"trip_seconds": ride.trip_seconds,
		"expected_seconds": ride.expected_seconds,
		"race": passenger.race,
		"look": passenger.look.to_save(passenger.race),
		"happiness": passenger.happiness,
		"shaken_seconds": passenger.shaken,
		"leeway": ride.leeway,
		"stops": ride.stops,
		"clock": ride.clock,
		"lounge_bonus": passenger.lounge_bonus,
		"quick_bonus": passenger.quick_bonus,
		"quest_bonus": passenger.quest_bonus,
		"returning": passenger.returning,
		"tour": passenger.tour.to_save() if passenger.tour else {},
	}
	saved.merge(passenger.get_ride_state())
	return saved


## The passenger [method to_save] gave, with their type found by its resource path in
## [param types] and their planets by name in [param planets]. Null when either isn't
## there.
static func from_save(
	saved: Dictionary, types: Dictionary[String, PassengerType], planets: Dictionary[String, Planet]
) -> Passenger:
	var kind: PassengerType = types.get(saved.get("type", ""))
	var to: Planet = planets.get(saved.get("destination", ""))
	if not kind or (not to and saved.get("destination", "") != ""):
		return null
	var passenger := Passenger.new(kind, to, float(saved.get("trip_seconds", 0.0)), 0.0)
	passenger.origin = planets.get(saved.get("origin", ""))
	passenger.name = saved.get("name", passenger.name)
	passenger.fare = float(saved.get("fare", 0.0))
	var ride := passenger.ride
	ride.expected_seconds = float(saved.get("expected_seconds", ride.expected_seconds))
	ride.leeway = float(saved.get("leeway", 0.0))
	ride.clock = float(saved.get("clock", 0.0))
	ride.stops = int(saved.get("stops", 0))
	passenger.race = int(saved.get("race", passenger.race)) as Race.Type
	passenger.look = AlienLook.from_save(saved.get("look", {}), passenger.race)
	passenger.happiness = float(saved.get("happiness", Passenger.BASE_HAPPINESS))
	passenger.shaken = float(saved.get("shaken_seconds", 0.0))
	passenger.lounge_bonus = float(saved.get("lounge_bonus", 0.0))
	passenger.quick_bonus = float(saved.get("quick_bonus", 0.0))
	passenger.quest_bonus = float(saved.get("quest_bonus", 0.0))
	passenger.returning = bool(saved.get("returning", false))
	passenger.tour = Tour.from_save(saved.get("tour", {}), planets)
	Passenger.load_ride_state(passenger, saved)
	return passenger
