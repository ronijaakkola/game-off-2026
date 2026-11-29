class_name BusShield
extends Node3D
## The bus's shield, which the Heat shielding upgrade fits
## ([constant BusTraits.Type.HEAT_SHIELD]). Raised ([method raise]), a pale bubble closes
## round the bus for [constant UP_SECONDS] ([constant CAPACITOR_UP_SECONDS] with Shield
## capacitors, [constant BusTraits.Type.SHIELD_CAPACITORS]): while it is up the star heats
## the bus not at all ([HeatZone]), and with Asteroid shielding ([method keeps_rocks_off])
## rocks neither slow it nor knock it ([AsteroidField]). Then it drops, and
## can't be raised again for [constant COOLDOWN_SECONDS]
## ([constant CAPACITOR_COOLDOWN_SECONDS]). Its last seconds up, the bubble flickers, so the
## player sees it is about to go; under Reduce motion it only dims.

## Seconds the shield stays up once raised.
const UP_SECONDS := 6.0
## Seconds after it drops before it can be raised again.
const COOLDOWN_SECONDS := 30.0
## The same two with Shield capacitors.
const CAPACITOR_UP_SECONDS := 9.0
const CAPACITOR_COOLDOWN_SECONDS := 20.0
## How far the bubble reaches from the bus's middle, and how flat it is on the orbit plane.
const RADIUS := 0.75
const FLATTEN := 0.6
## Seconds the bubble takes to close round the bus, and to open as the shield drops.
const GROW_SECONDS := 0.2
const FADE_SECONDS := 0.35
## Its last seconds up, the bubble flickers this many times a second.
const FLICKER_FROM := 1.5
const FLICKER_RATE := 6.0
const SHADER := preload("res://game/bus/bus_shield.gdshader")
## Played as it is raised, and as it drops.
const UP_SOUND := preload("res://game/bus/shield_up.ogg")
const DOWN_SOUND := preload("res://game/bus/shield_down.ogg")

## The bus it is on.
@export var bus: FrameshiftBus

# Seconds the shield stays up, and seconds until it can be raised again.
var _up_left := 0.0
var _cooldown_left := 0.0
# How long this time up and this cooldown last in all, as they were when each began.
var _up_length := UP_SECONDS
var _cooldown_length := COOLDOWN_SECONDS
# The bubble's material, held from the start so its shader compiles under the loading card.
var _material := ShaderMaterial.new()
# Made in _ready, so a shield that never enters the tree leaves nothing behind.
var _bubble: MeshInstance3D
var _look: Tween


func _ready() -> void:
	_material.shader = SHADER
	_bubble = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_bubble.mesh = sphere
	_bubble.material_override = _material
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.top_level = true
	_bubble.visible = false
	add_child(_bubble)


func _process(delta: float) -> void:
	if _up_left > 0.0:
		_up_left = maxf(_up_left - delta, 0.0)
		if _up_left == 0.0:
			_cooldown_length = (
				CAPACITOR_COOLDOWN_SECONDS if _has_capacitors() else COOLDOWN_SECONDS
			)
			_cooldown_left = _cooldown_length
			Audio.play_sfx(DOWN_SOUND)
			_drop_bubble()
	elif _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _bubble.visible and bus:
		_bubble.global_position = bus.global_position
		ShaderValues.show(_material, &"flicker", _flicker())


## Whether the bus has a shield: Heat shielding is researched.
func is_fitted() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.HEAT_SHIELD)


## Whether the shield is up now, keeping out the star's heat.
func is_up() -> bool:
	return _up_left > 0.0


## Whether it keeps the rocks' knocks out too while it is up: Asteroid shielding is
## researched.
func keeps_rocks_off() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.ASTEROID_SHIELD)


## Whether it can be raised now: fitted, down and cooled down.
func is_ready() -> bool:
	return is_fitted() and _up_left == 0.0 and _cooldown_left == 0.0


## The share of its time up that is left, from 1 as it is raised to 0 down.
func get_up_share() -> float:
	return _up_left / _up_length


## How far it has cooled down since it dropped, from 0 as it drops to 1 ready.
func get_recharge() -> float:
	return 1.0 - _cooldown_left / _cooldown_length


## Raises the shield, if it is ready.
func raise() -> void:
	if not is_ready():
		return
	_up_length = CAPACITOR_UP_SECONDS if _has_capacitors() else UP_SECONDS
	_up_left = _up_length
	Audio.play_sfx(UP_SOUND)
	_bubble.global_position = bus.global_position
	_bubble.visible = true
	if _look:
		_look.kill()
	_look = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var full := Vector3(1.0, FLATTEN, 1.0)
	_bubble.scale = full if Settings.reduce_motion else full * 0.6
	_look.tween_property(_bubble, "scale", full, GROW_SECONDS)
	_look.tween_method(_show_opacity, 0.0, 1.0, GROW_SECONDS)


func _has_capacitors() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.SHIELD_CAPACITORS)


func _drop_bubble() -> void:
	if _look:
		_look.kill()
	_look = create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	if not Settings.reduce_motion:
		_look.tween_property(_bubble, "scale", _bubble.scale * 1.25, FADE_SECONDS)
	_look.tween_method(_show_opacity, 1.0, 0.0, FADE_SECONDS)
	_look.chain().tween_callback(_bubble.hide)


func _show_opacity(value: float) -> void:
	_material.set_shader_parameter(&"opacity", value)


# How much the bubble dims now, from 0 to 1: nothing until its last FLICKER_FROM seconds,
# then a flicker, or under Reduce motion a steady dimming.
func _flicker() -> float:
	if _up_left <= 0.0 or _up_left > FLICKER_FROM:
		return 0.0
	if Settings.reduce_motion:
		return 0.5 * (1.0 - _up_left / FLICKER_FROM)
	return 0.5 + 0.5 * sin(TAU * FLICKER_RATE * _up_left)
