class_name PingRing
extends Node3D
## A thin white ring on the orbit plane that spreads from its middle and fades as it goes:
## the ring a capsule's beacon sends out, and the bus's horn. Its owner says how far along
## it is ([method show_spread]). Under Reduce motion it fades at its full size without
## spreading.

## Its colour, and how solid it starts.
const COLOR := Color(1.0, 1.0, 1.0)
const ALPHA := 0.7
## The share of its full size it starts at.
const START := 0.3

var _material := make_material()


## A ring that spreads out to [param radius], its line [param width] thick at full size.
func _init(radius: float, width: float) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - width
	ring.outer_radius = radius + width
	ring.rings = 48
	ring.ring_segments = 4
	ring.material = _material
	var mesh := MeshInstance3D.new()
	mesh.mesh = ring
	mesh.scale.y = 0.01
	add_child(mesh)


## Shows it [param spread] of the way out, from 0 as it leaves its middle to 1, where it
## has faded away. It starts to fade [param fade_from] of the way out: all the way from
## its middle, or later, for a ring whose full size should be seen.
func show_spread(spread: float, fade_from := 0.0) -> void:
	var size := 1.0 if Settings.reduce_motion else lerpf(START, 1.0, spread)
	scale = Vector3(size, 1.0, size)
	var faded := clampf((spread - fade_from) / (1.0 - fade_from), 0.0, 1.0)
	_material.albedo_color.a = ALPHA * (1.0 - faded)


## A ring's material, each ring's own, since it fades. What makes rings in the middle of
## play keeps one from the start, so its shader is compiled before the first ring shows.
static func make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(COLOR, ALPHA)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
