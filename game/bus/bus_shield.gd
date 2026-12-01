class_name BusShield
extends Node3D
## The bus's shield, which the Heat shielding upgrade fits
## ([constant BusTraits.Type.HEAT_SHIELD]). Raised ([method raise]), a pale bubble closes
## round the bus and stays until it is lowered ([method lower]) or the tank runs dry: while
## it is up only [constant HEAT_LEFT] of the star's heat reaches the bus ([HeatZone]), and
## rocks no longer knock it, though they still slow it ([AsteroidField]); with Asteroid
## surfing ([method surfs_rocks]) they don't, and it flies among them [constant SURF_BOOST]
## percent faster. While it is up, flying burns
## [constant UP_BURN] times the fuel, and more while it wards something off
## ([method ward_off]): [constant HEAT_BURN] times the heat, [constant ROCKS_BURN] times the
## rocks, or [constant SURF_BURN] times with Asteroid surfing, the larger when it wards off
## both. At rest the bus burns nothing, so it costs nothing docked.
## It drops as the bus jumps, to the next system or through a warp gate
## ([member system_jump]), and as the star chart opens ([member star_chart]), from which the
## bus goes to another star; it can't be raised through either, nor at the headquarters
## ([method StarMap.is_at_headquarters]).

## What the shield keeps off the bus.
enum Ward { HEAT, ROCKS }

## The share of the star's heat that still reaches the bus while the shield is up.
const HEAT_LEFT := 0.25
## The fuel burnt flying, as a multiple of the usual, while the shield is up, while it
## keeps the heat off, and while it keeps the rocks off, without Asteroid surfing and with it.
const UP_BURN := 1.5
const HEAT_BURN := 3.0
const ROCKS_BURN := 4.0
const SURF_BURN := 2.0
## How much faster the bus may fly among the rocks while it surfs them, in percent of its top
## speed ([AsteroidField]).
const SURF_BOOST := 20.0
## How far the bubble reaches from the bus's middle, and how flat it is on the orbit plane.
const RADIUS := 0.65
const FLATTEN := 0.85
## Seconds the bubble takes to close round the bus, and to open as the shield drops.
const CLOSE_SECONDS := 0.4
const OPEN_SECONDS := 0.5
## How far the closing edge follows the bubble's height (the shader's `sweep`): it climbs
## the bubble as it closes, and opens as holes all over it.
const CLOSE_SWEEP := 0.7
const OPEN_SWEEP := 0.0
const SHADER := preload("res://game/bus/bus_shield.gdshader")
## Played as it is raised, and as it drops.
const UP_SOUND := preload("res://game/bus/shield_up.ogg")
const DOWN_SOUND := preload("res://game/bus/shield_down.ogg")

## The bus it is on, whose tank it burns.
@export var bus: FrameshiftBus
## Drops the shield while a jump is under way. None, and nothing does.
@export var system_jump: SystemJump
## Drops the shield while it is open. None, and nothing does.
@export var star_chart: StarChart
## Says whether the bus is at the headquarters, where the shield can't be raised. None, and
## it always can be.
@export var star_map: StarMap

var _up := false
# The last process frame each Ward said the shield kept it off, -1 for never.
var _warded_frames: Dictionary[Ward, int] = {Ward.HEAT: -1, Ward.ROCKS: -1}
# The bubble's material, held from the start so its shader compiles under the loading card.
var _material := ShaderMaterial.new()
# Made in _ready, so a shield that never enters the tree leaves nothing behind.
var _bubble: MeshInstance3D
var _look: Tween
# How far the bubble has closed, or under Reduce motion faded in: 0 gone, 1 whole.
var _shown := 0.0
# Seconds the bubble's clouds have drifted for: the time it has shown outside Reduce motion.
var _drift_time := 0.0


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
	if _up:
		var tank := bus.get_fuel_tank()
		tank.burn_scale = get_burn_scale()
		if tank.is_empty() or not _may_be_up():
			lower()
	if _bubble.visible and bus:
		_bubble.global_position = bus.global_position
		if not Settings.reduce_motion:
			_drift_time += delta
			_material.set_shader_parameter(&"drift_time", _drift_time)


## Whether the bus has a shield: Heat shielding is researched.
func is_fitted() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.HEAT_SHIELD)


## Whether the shield is up now, keeping out the star's heat.
func is_up() -> bool:
	return _up


## Says the shield keeps [param ward] off the bus this frame, so flying burns more fuel.
## Whatever it wards off says so every frame it does.
func ward_off(ward: Ward) -> void:
	_warded_frames[ward] = Engine.get_process_frames()


## Whether it is up and kept [param ward] off the bus this frame or the last, whichever of
## the two processes first.
func is_warding(ward: Ward) -> bool:
	return _up and _warded_frames[ward] >= Engine.get_process_frames() - 1


## The fuel burnt flying now, as a multiple of the usual: 1 with the shield down.
func get_burn_scale() -> float:
	if not _up:
		return 1.0
	var scale := HEAT_BURN if is_warding(Ward.HEAT) else UP_BURN
	if is_warding(Ward.ROCKS):
		scale = maxf(scale, SURF_BURN if surfs_rocks() else ROCKS_BURN)
	return scale


## Whether, while it is up, the rocks don't slow the bus either and it burns less among
## them: Asteroid surfing is researched.
func surfs_rocks() -> bool:
	return bus != null and bus.get_stats().get_traits().has(BusTraits.Type.ASTEROID_SURFING)


## Whether it can be raised now: fitted, down, with fuel in the tank to burn, and neither
## jumping nor at the headquarters.
func is_ready() -> bool:
	return is_fitted() and not _up and not bus.get_fuel_tank().is_empty() and _may_be_up()


## Raises the shield if it is down, lowers it if it is up.
func toggle() -> void:
	if _up:
		lower()
	else:
		raise()


## Raises the shield, if it is ready.
func raise() -> void:
	if not is_ready():
		return
	_up = true
	Audio.play_sfx(UP_SOUND)
	_bubble.global_position = bus.global_position
	if not _bubble.visible:
		# From nothing; one still opening closes again from where it has got to.
		_shown = 0.0
		var full := Vector3(1.0, FLATTEN, 1.0)
		_bubble.scale = full if Settings.reduce_motion else full * 0.9
		_bubble.visible = true
	_show_change(true)


## Lowers the shield, if it is up.
func lower() -> void:
	if not _up:
		return
	_up = false
	bus.get_fuel_tank().burn_scale = 1.0
	Audio.play_sfx(DOWN_SOUND)
	_show_change(false)


# Whether the shield may be up here and now: not through a jump, with the star chart open,
# nor at the headquarters.
func _may_be_up() -> bool:
	if system_jump and system_jump.is_jumping():
		return false
	if star_chart and star_chart.is_open():
		return false
	return not (star_map and star_map.is_at_headquarters())


# Closes the bubble along its edge, or opens it and hides it, from as far closed and as
# large as it is now. Under Reduce motion it fades whole instead.
func _show_change(closing: bool) -> void:
	if _look:
		_look.kill()
	var to := 1.0 if closing else 0.0
	var seconds := CLOSE_SECONDS if closing else OPEN_SECONDS
	var fading := Settings.reduce_motion
	_material.set_shader_parameter(&"sweep", CLOSE_SWEEP if closing else OPEN_SWEEP)
	_material.set_shader_parameter(&"opacity", _shown if fading else 1.0)
	_material.set_shader_parameter(&"raised", 1.0 if fading else _shown)
	_look = create_tween().set_parallel()
	_look.tween_method(_show.bind(&"opacity" if fading else &"raised"), _shown, to, seconds)
	if not fading:
		var full := Vector3(1.0, FLATTEN, 1.0)
		(
			_look
			. tween_property(_bubble, "scale", full if closing else full * 1.1, seconds)
			. set_ease(Tween.EASE_OUT)
			. set_trans(Tween.TRANS_CUBIC)
		)
	if not closing:
		_look.chain().tween_callback(_bubble.hide)


func _show(value: float, parameter: StringName) -> void:
	_shown = value
	_material.set_shader_parameter(parameter, value)
