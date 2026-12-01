class_name FrameshiftDrive
extends RefCounted
## The bus's frameshift drive, charged by hand. While the player holds the Frameshift key
## ([member held]) it charges, and it is charged after [member charge_time]. Let go, it
## drains back [member drain] times as fast as it charged. The bus decides when a charge
## starts and what being charged or drained does.
## Docking starts a stop ([method begin_stop]). With the Warm drive, once those getting off
## are off, the drive stays warm for [member quick_time] ([method wait]), and leaving while
## it is warm is a quick stop. Warm, it holds a charge, full as the stop starts, that drains
## to empty as the warmth runs out; held, it charges from there, and let go while still
## warm, what it has charged drains on, to empty as the warmth runs out. A charge started
## warm and held past that is a quick stop too. Without the Warm drive there is no quick stop.

## Seconds of holding from empty to charged.
var charge_time: float
## How many times faster the charge drains than it builds, once let go cold.
var drain := 2.0
## Seconds after those getting off are off for which the drive stays warm, with the Warm
## drive: leaving within them is a quick stop.
var quick_time: float
## Whether the player holds the Frameshift key. The bus lets go for them when it leaves or
## its course is cleared, so a key held through either doesn't charge the next one.
var held := false

var _charged := 0.0
# The charge the drive holds while warm and not charging, from 0 to 1.
var _warmth := 0.0
# Seconds left of the warm stop. 0 when cold.
var _warm_left := 0.0
# The charge under way started warm and hasn't been let go.
var _warm_charge := false
var _charge_stat: Stat


## Made with the bus's [param charge] for [member charge_time] and [param quick] for
## [member quick_time].
func _init(charge: float, quick: float) -> void:
	charge_time = charge
	quick_time = quick


## Makes [member charge_time] [param stat]'s value from now on, as upgrades change it.
func follow(stat: Stat) -> void:
	_charge_stat = stat
	charge_time = stat.get_value()
	stat.changed.connect(_on_charge_stat_changed)


## Empties the charge. A warm charge goes back to being the warmth, as when let go.
func clear() -> void:
	if _warm_charge and is_warm():
		_warmth = get_progress()
	_charged = 0.0
	_warm_charge = false


## Starts a charge: from the warmth while warm, else from empty.
func start() -> void:
	clear()
	if is_warm():
		_charged = _warmth * charge_time
		_warm_charge = true
	_warmth = 0.0


## Charges while held and drains while not. A warm charge let go while the drive is still
## warm goes back to being its warmth, so it is drained at once.
func advance(delta: float) -> void:
	if held:
		_charged = minf(_charged + delta, charge_time)
		return
	if _warm_charge:
		_warm_charge = false
		if is_warm():
			_warmth = get_progress()
			_charged = 0.0
			return
	_charged = maxf(_charged - delta * drain, 0.0)


func is_charged() -> bool:
	return _charged >= charge_time


## Empty and let go: the charge is over without leaving.
func is_drained() -> bool:
	return not held and _charged <= 0.0


## Whether the charge under way started warm and hasn't been let go.
func is_warm_charge() -> bool:
	return _warm_charge


## How far it has charged, from 0 to 1.
func get_progress() -> float:
	return clampf(_charged / charge_time, 0.0, 1.0) if charge_time > 0.0 else 1.0


## Seconds of holding still needed to be charged, from where it is or the warmth.
func get_time_left() -> float:
	return maxf(charge_time - maxf(_charged, _warmth * charge_time), 0.0)


## The bus docked: a stop starts, with the drive warm for [member quick_time] if
## [param warm] (the Warm drive, unless towed in or in from a stargate).
func begin_stop(warm: bool) -> void:
	_warm_left = quick_time if warm else 0.0
	_warmth = 1.0 if is_warm() else 0.0


## The bus left, or its stop is no quick one: cold, and no quick stop ahead.
func end_stop() -> void:
	_warmth = 0.0
	_warm_left = 0.0
	_warm_charge = false


## The stop runs on for [param delta] seconds, once those getting off are off: the warmth
## drains so that it is empty as the drive goes cold.
func wait(delta: float) -> void:
	if not is_warm():
		return
	_warmth = maxf(_warmth * (1.0 - delta / _warm_left), 0.0) if delta < _warm_left else 0.0
	_warm_left = maxf(_warm_left - delta, 0.0)


## Whether leaving now is a quick stop: while warm, or on a charge started warm and never
## let go.
func is_quick_stop() -> bool:
	return is_warm() or _warm_charge


## Whether the stop's warm time is still running.
func is_warm() -> bool:
	return _warm_left > 0.0


## The charge the drive holds while warm, from 1 just docked to 0 cold.
func get_warmth() -> float:
	return _warmth


func _on_charge_stat_changed() -> void:
	charge_time = _charge_stat.get_value()
