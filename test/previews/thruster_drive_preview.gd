extends Node
## The game started in Sol, docked at Mars, with a bus that has Speed 3, the shield with
## Asteroid surfing (the Shield key raises it, to surf the rocks) and Major Tim's
## Slipstream, to drive (F6) through capsules and the asteroid field just outside Mars and
## watch the thrusters' exhaust and trail grow with the speed. Capsules that hold still are
## kept scattered from Mars's orbit out past the field, the tank is kept full, and in flight
## the bus's speed shows in the top left corner as a share of the bare bus's top speed. With
## `slingshot` after `--`, the bus has the Slingshot too: `-- slingshot`.

## How many capsules are kept adrift, and between which distances from the star.
const CAPSULES := 14
const CAPSULE_NEAR := 9.5
const CAPSULE_FAR := 15.5
## What each capsule pays, in credits.
const CAPSULE_CREDITS := 5
## How fast the speed readout follows the bus, per second.
const READOUT_EASE := 8.0

var _bus: FrameshiftBus
var _capsules: CapsuleField
var _star := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _readout: Label
var _last_at := Vector3.INF
var _speed := 0.0


# Before the solar system's own, so it starts the run in Sol.
func _enter_tree() -> void:
	_bus = find_child("Bus") as FrameshiftBus
	_bus.start_planet = find_child("Mars") as Planet


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_readout = Label.new()
	_readout.position = Vector2(24.0, 72.0)
	_readout.add_theme_font_size_override(&"font_size", 28)
	layer.add_child(_readout)
	await get_tree().process_frame
	var stats := _bus.get_stats()
	stats.add_modifier(StatModifier.new(BusStats.Type.MAX_SPEED, StatModifier.Kind.PERCENT, 30.0))
	stats.get_traits().add(BusTraits.Type.HEAT_SHIELD)
	stats.get_traits().add(BusTraits.Type.ASTEROID_SURFING)
	if "slingshot" in OS.get_cmdline_user_args():
		stats.get_traits().add(BusTraits.Type.SLINGSHOT)
	(find_child("TimGadgets") as TimGadgets).give(Gadget.make(Gadget.SLIPSTREAM))
	_capsules = find_child("CapsuleField") as CapsuleField
	_star = (find_child("StarMap") as StarMap).get_current().global_position


func _process(delta: float) -> void:
	if _capsules == null:
		return
	var tank := _bus.get_fuel_tank()
	tank.fuel = tank.capacity
	while _capsules.get_capsules().size() < CAPSULES:
		var angle := _rng.randf() * TAU
		var distance := _rng.randf_range(CAPSULE_NEAR, CAPSULE_FAR)
		_capsules.place(_star + Vector3(cos(angle), 0.0, sin(angle)) * distance, CAPSULE_CREDITS)
	var at := _bus.global_position
	if _last_at.is_finite() and delta > 0.0:
		var moved := at.distance_to(_last_at) / delta
		_speed = lerpf(_speed, moved, 1.0 - exp(-READOUT_EASE * delta))
	_last_at = at
	var flying := _bus.state == FrameshiftBus.State.FLYING
	_readout.text = "×%.2f the bare bus's top speed" % (_speed / _bus.max_speed) if flying else ""
