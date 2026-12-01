extends Node
## The solar system with the bus status panel mid-trip, for capturing it: 8 seats, 3 of
## them taken, and the bus already flying from Ember to Terra, since the drive charges
## at once and the key is held. With "ready" after `--`, the key isn't held, so the bus
## waits at Ember with its course set. With "low", the tank is down to a tenth, and with
## "empty", dry. With "hot",
## the temperature holds past where the gauge warns; with "overheated", the bus cools down.
## With "honk", the bus has its horn and has just honked, its ring starting out, and every
## planet in reach answers, the lines together holding room for them. With "shield", the
## bus has its shield and has just raised it; with "shield_down", it has it and leaves it
## down. With "credits", the player has 50 credits, enough for the station's fuel button to
## be on.

const SEATS := 8
const ON_BOARD := 3

# The bus to hold hot, with "hot".
var _bus: FrameshiftBus


func _ready() -> void:
	var system := $SolarSystem as Node3D
	var cabin := system.get_node(^"Cabin") as Cabin
	var bus := system.get_node(^"Bus") as FrameshiftBus
	var waiting := system.get_node(^"WaitingPassengers") as WaitingPassengers
	cabin.seats = SEATS
	var home := bus.get_docked_planet()
	while cabin.get_passengers().size() < ON_BOARD:
		cabin.board(waiting.create(home))
	bus.charge_time = 0.0
	bus.plot_course(RouteStop.at_planet(system.get_node(^"World/Vela/Terra") as Planet))
	var args := OS.get_cmdline_user_args()
	bus.frameshift_held = "ready" not in args
	if "honk" in args:
		bus.get_stats().get_traits().add(BusTraits.Type.HONK)
		var horn := system.get_node(^"BusHorn") as BusHorn
		horn.chance = 1.0
		waiting.max_total = waiting.count_all() + 3
		horn.honk()
	if "shield" in args or "shield_down" in args:
		bus.get_stats().get_traits().add(BusTraits.Type.HEAT_SHIELD)
	if "shield" in args:
		(system.get_node(^"BusShield") as BusShield).raise()
	if "credits" in args:
		(system as SolarSystem).get_ledger().credits = 50
	if "low" in args:
		var tank := bus.get_fuel_tank()
		tank.fuel = tank.capacity * 0.1
	elif "empty" in args:
		bus.get_fuel_tank().fuel = 0.0
	if "overheated" in args:
		bus.temperature.set_temperature(bus.temperature.overheat_temperature)
	elif "hot" in args:
		_bus = bus


# Hot, it holds the temperature where the gauge warns, however far the bus is from the star.
func _process(_delta: float) -> void:
	if _bus:
		_bus.temperature.set_temperature(BusStatusPanel.TEMPERATURE_HIGH + 5.0)
