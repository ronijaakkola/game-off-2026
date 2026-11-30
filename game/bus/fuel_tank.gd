class_name FuelTank
extends Node
## The bus's fuel. It burns by distance flown, so a reroute costs only the distance it adds.
## It starts full.

## The tank ran dry: [member fuel] reached 0.
signal emptied

## How much fuel a full tank holds: the base of the FUEL_CAPACITY stat it follows
## ([method follow]). Shrunk below [member fuel], it spills what no longer fits; grown, the
## new room starts empty.
@export_range(1.0, 1000.0, 1.0) var capacity := 100.0:
	set(value):
		capacity = value
		fuel = minf(fuel, capacity)
## Fuel burnt per unit flown, before the FUEL_BURN stat scales it. A full tank flies
## [member capacity] / this far.
@export_range(0.0, 100.0, 0.05) var burn_per_unit := 2.5

## The burn as a multiple of the usual, on top of the FUEL_BURN stat: above 1 while the
## bus's shield is up ([BusShield]). It scales flying only, so a bus at rest burns nothing.
var burn_scale := 1.0

## The fuel left, from 0 to [member capacity].
var fuel := capacity

var _stats: BusStats


func _ready() -> void:
	fuel = capacity


## Makes [member capacity] the base of [param stats]' FUEL_CAPACITY, and from then on its
## value, as upgrades change it. The stats' FUEL_BURN scales the burn.
func follow(stats: BusStats) -> void:
	_stats = stats
	var stat := stats.get_stat(BusStats.Type.FUEL_CAPACITY)
	stat.base = capacity
	stat.changed.connect(_on_capacity_stat_changed)


## Burns the fuel for [param distance] flown. Emits [signal emptied] once, when it runs dry.
func burn(distance: float) -> void:
	if is_empty() or distance <= 0.0:
		return
	fuel = maxf(fuel - distance * get_burn_per_unit(), 0.0)
	if is_empty():
		emptied.emit()


## Fuel burnt per unit flown now: [member burn_per_unit] scaled by the FUEL_BURN stat and
## [member burn_scale].
func get_burn_per_unit() -> float:
	var scale := _stats.get_stat(BusStats.Type.FUEL_BURN).get_value() if _stats else 1.0
	return burn_per_unit * scale * burn_scale


## Empties the tank at once. Emits [signal emptied] unless it already was empty.
func drain() -> void:
	if is_empty():
		return
	fuel = 0.0
	emptied.emit()


## Adds [param amount] of fuel, up to [member capacity].
func refuel(amount: float) -> void:
	fuel = minf(fuel + maxf(amount, 0.0), capacity)


## Fills the tank to [member capacity].
func fill() -> void:
	fuel = capacity


func is_empty() -> bool:
	return fuel <= 0.0


## How full the tank is, from 0 to 1.
func get_fraction() -> float:
	return fuel / capacity if capacity > 0.0 else 0.0


func _on_capacity_stat_changed() -> void:
	capacity = _stats.get_stat(BusStats.Type.FUEL_CAPACITY).get_value()
