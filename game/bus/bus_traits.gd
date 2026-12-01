class_name BusTraits
extends RefCounted
## The bus's traits: features an upgrade unlocks, which the bus either has or doesn't, such
## as the waiting markers. Where a [Stat] is a number, a trait is a switch: whatever shows or
## does the feature asks [method has] first, and follows [signal changed] to show or hide it
## when it comes or goes. Upgrades hand theirs to [method add]. A trait added twice, as by
## two upgrades that both unlock it, stays until both take it back out.

## The bus gained or lost [param type]: [method has] for it changed.
signal changed(type: Type)

## A feature an upgrade unlocks. A [code].tres[/code] saves a type as its number, so each
## keeps its own: a new one takes the next unused number.
enum Type {
	## Shows how much fuel the course will burn. No upgrade gives it for now.
	FUEL_FORECAST = 0,
	## Shows how many passengers wait at each planet, under its name.
	WAITING_MARKERS = 1,
	## Lets passengers take short naps ([Comfort]).
	PILLOWS = 2,
	## Lets passengers sleep long, with their clock slower still. Beats pillows.
	SLEEPING_PODS = 3,
	## Games on board: happier passengers, and longer shows on the entertainment system.
	GAMING_SYSTEM = 4,
	## Shows on board: happier passengers, who now and then watch one, their clock slower
	## while they do.
	ENTERTAINMENT_SYSTEM = 5,
	## Hungry passengers fetch their own food from it, one at a time ([Amenity]).
	FOOD_DISPENSER = 6,
	## Robots bring hungry passengers their food, several at a time ([Amenity]).
	SERVING_ROBOTS = 7,
	## The pointer over a planet shows who waits there, with the waiting markers.
	STATION_CAMERAS = 8,
	## Someone picked up rides happier the longer they waited ([WaitingPassengers]).
	WAITING_LOUNGE = 9,
	## Happy passengers tip on top of what they pay ([Cabin]).
	TIP_JAR = 10,
	## Someone picked up asks for their first things later ([Cabin]).
	FREE_COFFEE = 11,
	## Those in a line lean harder toward a destination someone in it already has
	## ([WaitingPassengers]).
	TIMETABLES = 12,
	## Docked, the drive stays warm for a while, holding a charge that drains as it cools,
	## and leaving on it is a quick stop ([FrameshiftDrive]).
	WARM_DRIVE = 13,
	## Docked at a planet that sells fuel, the pump fills the tank by itself ([FuelPump]).
	PIT_CREW = 14,
	## Collecting a capsule also fills the tank ([CapsuleField]).
	RESERVE_TANK = 15,
	## Warping through a gate costs half the fuel ([GateService]).
	GATE_TUNING = 16,
	## Those in a line lean toward where someone on board is going ([WaitingPassengers]).
	DESTINATION_SIGN = 17,
	## A 5-star ride earns an extra research point ([Cabin]).
	HAPPINESS_SURVEY = 18,
	## Business passengers put up with more stops ([Cabin]).
	BUSINESS_CLASS = 19,
	## The player can kick passengers off the bus from their cards ([PassengerPanel]).
	AIRLOCK = 20,
	## Docked at any planet, the player can research there, lab or not ([ResearchLab]).
	REMOTE_TERMINAL = 22,
	## The research screen sells research points for credits ([ResearchLab]).
	RESEARCH_GRANT = 23,
	## The bus has a horn, and the bus bar its Honk key ([BusHorn]).
	HONK = 24,
	## Docked, the player can move the star system's pair of warp gates ([GateMover]).
	GATE_MOVER = 25,
	## Flying near a planet, the bus flies faster for a while ([Slingshot]).
	SLINGSHOT = 26,
	## The bus has a shield, and the bus bar its Shield key ([BusShield]).
	HEAT_SHIELD = 27,
	## Flying in a star's heat zone fills the tank ([SolarFuel]).
	SOLAR_FUEL = 30,
	## Flying near a passenger's destination, the player can drop them off there
	## ([ExpressService]).
	EXPRESS_SERVICE = 31,
	## With the shield up, the rocks don't slow the bus and it burns less among them
	## ([BusShield]).
	ASTEROID_SURFING = 32,
	## Every passenger's ride clock runs slower on board, whatever they are doing ([Comfort]).
	TIME_DILATION = 33,
	## Someone a honk brings may be a business passenger ([BusHorn]).
	BUSINESS_HORN = 34,
	## Everyone who rates a ride five stars comes back, sooner and more often
	## ([ReturningPassengers]).
	LOYALTY_PROGRAM = 35,
}

# How many times each trait the bus has was added and not yet taken out.
var _counts: Dictionary[Type, int] = {}


## Whether the bus has [param type].
func has(type: Type) -> bool:
	return _counts.has(type)


## Gives the bus [param type] until [method remove] takes it back out.
func add(type: Type) -> void:
	_counts[type] = _counts.get(type, 0) + 1
	if _counts[type] == 1:
		changed.emit(type)


## Takes [param type] back out. Added twice, the bus keeps it until it is taken out twice.
func remove(type: Type) -> void:
	if not _counts.has(type):
		return
	_counts[type] -= 1
	if _counts[type] > 0:
		return
	_counts.erase(type)
	changed.emit(type)
