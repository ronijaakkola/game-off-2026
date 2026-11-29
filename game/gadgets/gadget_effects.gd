class_name GadgetEffects
extends Node
## What Tim's Gadgets do, each from when Major Tim gives it ([member gadgets]) to the end
## of the run:
## the homing beacon has one more capsule drift at a time in every star system and the
## next appear sooner ([member capsules]); the capsule vacuum draws the capsules near the
## bus toward it; and with the slipstream, collecting a capsule lifts the bus's top speed
## for a moment.

## How many more capsules drift at once with the homing beacon, and the share of the usual
## wait between one appearing and the next.
const BEACON_EXTRA := 1
const BEACON_WAIT := 0.7
## How near the bus the capsule vacuum reaches, in units, and how fast a capsule in reach
## floats toward the bus, in units a second.
const VACUUM_REACH := 1.5
const VACUUM_SPEED := 1.5
## How long the slipstream's burst lasts, in seconds, and the percent it adds to the bus's
## top speed.
const SLIPSTREAM_SECONDS := 2.0
const SLIPSTREAM_PERCENT := 50.0

@export var gadgets: TimGadgets
@export var capsules: CapsuleField
@export var bus: FrameshiftBus

var _vacuum := false
var _slipstream := false
# The slipstream's burst, and the seconds left of it: 0 with none.
var _burst := StatModifier.new(
	BusStats.Type.MAX_SPEED, StatModifier.Kind.PERCENT, SLIPSTREAM_PERCENT
)
var _burst_left := 0.0


func _ready() -> void:
	for gadget: Gadget in gadgets.get_gadgets():
		_start(gadget)
	gadgets.given.connect(_start)
	gadgets.put_back.connect(_start)
	capsules.collected.connect(_on_capsule_collected)


func _process(delta: float) -> void:
	if _vacuum:
		_draw_in(delta)
	if _burst_left > 0.0:
		_burst_left -= delta
		if _burst_left <= 0.0:
			bus.get_stats().remove_modifier(_burst)


## Whether the slipstream's burst is on.
func is_bursting() -> bool:
	return _burst_left > 0.0


# [param gadget] works from now on.
func _start(gadget: Gadget) -> void:
	match gadget.id:
		Gadget.BEACON:
			var more: Array[int] = []
			for most: int in capsules.max_capsules:
				more.append(most + BEACON_EXTRA)
			capsules.max_capsules = more
			capsules.min_interval *= BEACON_WAIT
			capsules.max_interval *= BEACON_WAIT
		Gadget.VACUUM:
			_vacuum = true
		Gadget.SLIPSTREAM:
			_slipstream = true


# The capsules within the vacuum's reach float toward the bus.
func _draw_in(delta: float) -> void:
	var at := RouteStop.flat(bus.global_position)
	for capsule: Capsule in capsules.get_capsules():
		var away := at - capsule.get_flat_position()
		var distance := away.length()
		if distance > 0.0 and distance < VACUUM_REACH:
			capsule.global_position += away / distance * minf(VACUUM_SPEED * delta, distance)


# A burst starts, or one under way starts over.
func _on_capsule_collected() -> void:
	if not _slipstream:
		return
	if _burst_left <= 0.0:
		bus.get_stats().add_modifier(_burst)
	_burst_left = SLIPSTREAM_SECONDS
