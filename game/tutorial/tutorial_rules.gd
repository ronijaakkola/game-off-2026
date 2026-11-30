class_name TutorialRules
extends RefCounted
## What the [Tutorial] changes about the game while it runs, and puts back once it is over
## ([method lift]): who waits where, what the HUD holds back, what the player can't do, and
## the numbers that make the ride teach what it should. Only home and the destination have
## lines, with one passenger at home, always of [constant Tutorial.PASSENGER_RACE] so every
## tutorial looks the same, and nobody joins or leaves a line. The lab badges hide. The
## station has no fuel button until the tutorial shows it, and that one is off until it says
## so, nor a Board all or Research button, and the On board panel holds arrivals. Fuel costs
## what it does in the game, a trip between home and the destination burns half the tank
## ([method set_trip_burn]) and the way home whatever share [WayHome] asks for
## ([method set_burn]), and the passenger pays [constant FARE] ([method hold_fare]). Home
## again, the pump fills the tank by itself, for free ([method fill_up]). The way home can
## hold the bus still in flight ([method freeze_bus]). Once it is over, the bus moves,
## the pump is back to normal, no capsule it put out is left adrift, and the lab badges and
## the Research button stay hidden until the mechanic opens research ([MechanicCall]).

## What the passenger pays, what the capsule on the way home holds ([WayHome]), and what
## filling up at the destination after the trip costs: they leave the player with
## [constant CREDITS].
const FARE := 77.0
const CAPSULE_CREDITS := 50
const REFUEL_CREDITS := 7
## What the tutorial leaves the player with, the first upgrade's price: what a run starts
## with after it, skipped or left out too ([SolarSystem]).
const CREDITS := 120
## How a run left without the tutorial's ride, skipped before it or left out, counts it
## rated ([SolarSystem]).
const STARS := 4.0
## The share of the tank a trip between home and the destination burns.
const TRIP_FUEL := 0.5

var _tutorial: Tutorial
# What it changed, as it was.
var _burn := 0.0
var _warm_time := 0.0


func _init(tutorial: Tutorial) -> void:
	_tutorial = tutorial


## Changes the game for the tutorial.
func apply() -> void:
	var t := _tutorial
	t.waiting.set_process(false)
	t.waiting.set_planets([t.home, t.destination])
	t.waiting.deal_next(Tutorial.PASSENGER_RACE)
	t.waiting.add(t.home)
	# Decided now, so their row shows the fare they will pay.
	t.waiting.get_waiting(t.home)[0].fare = FARE
	t.lab_badges.hide()
	t.dock_panel.research_hidden = true
	t.dock_panel.fuel_hidden = true
	t.dock_panel.fuel_locked = true
	t.dock_panel.board_all_hidden = true
	t.passenger_panel.arrivals_held = true
	_burn = t.bus.get_fuel_tank().burn_per_unit
	_warm_time = t.bus.warm_time


## Puts the game back as it was, and fills the tank, so the run proper starts full
## however much the tutorial's trips burnt.
func lift() -> void:
	var t := _tutorial
	t.waiting.set_process(true)
	t.dock_panel.fuel_hidden = false
	t.dock_panel.fuel_locked = false
	t.dock_panel.board_all_hidden = false
	t.passenger_panel.arrivals_held = false
	t.bus.get_fuel_tank().burn_per_unit = _burn
	t.bus.warm_time = _warm_time
	t.bus.get_fuel_tank().fill()
	t.capsules.clear()
	t.fuel_pump.free_fill = false
	freeze_bus(false)


## Has the pump fill the tank by itself, fast and for free, so the gauge rises to the full
## tank the run starts on.
func fill_up() -> void:
	_tutorial.fuel_pump.free_fill = true


## Burns fuel so that the way from where the bus is to where it docks at [param goal] takes
## TRIP_FUEL of the tank.
func set_trip_burn(goal: Planet) -> void:
	var bus := _tutorial.bus
	var tank := bus.get_fuel_tank()
	var stop := RouteStop.at_planet(goal).get_target(bus.global_position, bus.dock_gap)
	tank.burn_per_unit = TRIP_FUEL * tank.capacity / bus.global_position.distance_to(stop)


## Keeps the drive warm for as long as the bus holds in space, while [param on], so a
## course set there leaves at once; off, it stays warm as long as it does in the game.
func hold_warm(on: bool) -> void:
	_tutorial.bus.warm_time = INF if on else _warm_time


## Holds the bus still where it is, its sound with it, while [param on]; the rest of the
## game runs, so the guide card, the camera and a right click on the map still work.
func freeze_bus(on: bool) -> void:
	_tutorial.bus.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Burns fuel so that [param distance] takes [param share] of the tank.
func set_burn(share: float, distance: float) -> void:
	var tank := _tutorial.bus.get_fuel_tank()
	tank.burn_per_unit = share * tank.capacity / distance


## Holds the game paused, or lets it go, with the portraits still moving.
func pause(on: bool) -> void:
	var t := _tutorial
	t.portrait_studio.process_mode = (Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT)
	if on:
		PauseMenu.hold(t)
	else:
		PauseMenu.release(t)


## Keeps what [param passenger] pays at FARE however they rate the ride. They pay by the
## stars they rate it once they arrive, with what its timing adds then
## ([method Passenger.arrive]), so the fare is set by those.
func hold_fare(passenger: Passenger) -> void:
	var arriving := passenger.happiness + passenger.ride.get_timing()
	var share := minf(arriving, Passenger.MAX_HAPPINESS) / Passenger.MAX_HAPPINESS
	var stars := roundf(share * Passenger.MAX_STARS)
	passenger.fare = FARE / Payment.multiple(stars)
