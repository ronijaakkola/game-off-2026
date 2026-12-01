class_name PortraitWear
extends RefCounted
## What an [AlienPortrait] wears that its model doesn't have, such as glasses, built from
## plain shapes in the portraits' two-tone light, as a passenger's food is. Each piece hangs
## from the head, so it sways, nods and leans with it.

## The shapes glasses come in: round rims, or aviators, flat on top over a lens that
## rounds out below.
enum Shape { ROUND = 0, AVIATOR = 1 }

## A round lens's rim, inside and outside, in eye radii, and how far in front of the eye
## it sits.
const RIM := Vector2(1.12, 1.38)
const RIM_FORWARD := 0.45
## An aviator lens's outline round its middle, in eye radii, from the top by the nose
## round the top and the outer side: x away from the nose, y up. It is wider at the top,
## and its side by the nose slants away from it on the way down, leaving room for the nose.
const AVIATOR: Array[Vector2] = [
	Vector2(-1.0, 0.92),
	Vector2(0.25, 1.0),
	Vector2(1.3, 0.92),
	Vector2(1.6, 0.4),
	Vector2(1.5, -0.4),
	Vector2(1.05, -1.05),
	Vector2(0.2, -1.3),
	Vector2(-0.55, -1.0),
	Vector2(-0.9, -0.3),
	Vector2(-1.1, 0.5),
]
## How much bigger than [constant AVIATOR] the lenses are, how thick their rims are, and
## how far apart the lenses' edges stay at the nose, all in eye radii.
const AVIATOR_SIZE := 1.35
const AVIATOR_RIM := 0.24
const AVIATOR_GAP := 0.3
## How far in front of the eyes aviators sit, in eye radii: further than round rims, as
## they reach over more of the face, which bulges between the eyes.
const AVIATOR_FORWARD := 1.0
## Points of the outline between two of [constant AVIATOR]'s.
const AVIATOR_STEPS := 6
## How thick the bridge between aviators is, in eye radii, and how high it crosses, as a
## share of the lens's top.
const BAR := 0.16
const BRIDGE_HEIGHT := 0.45


## Puts glasses in [param color] and [param shape] on [param portrait], already in the tree:
## a rim in front of each eye and a bridge between them.
static func add_glasses(portrait: AlienPortrait, color: Color, shape := Shape.ROUND) -> void:
	var worn := on_head(portrait, "Glasses")
	var radius := eye_radius(portrait)
	var centres := eye_centres(portrait)
	var front := centres[0].z
	for centre: Vector3 in centres:
		front = maxf(front, centre.z)
	front += radius * RIM_FORWARD
	if shape == Shape.AVIATOR:
		front += radius * (AVIATOR_FORWARD - RIM_FORWARD)
		_add_aviators(worn, centres, radius, front, color)
	else:
		_add_round(worn, centres, radius, front, color)


# Round rims. Two eyes close together share the rim between them.
static func _add_round(
	worn: Node3D, centres: Array[Vector3], radius: float, front: float, color: Color
) -> void:
	var outer := radius * RIM.y
	if centres.size() > 1:
		outer = minf(outer, absf(centres[0].x - centres[1].x) / 2.0 + radius * 0.06)
	var rim := TorusMesh.new()
	rim.inner_radius = outer - radius * (RIM.y - RIM.x)
	rim.outer_radius = outer
	rim.rings = 32
	rim.ring_segments = 8
	for centre: Vector3 in centres:
		var lens := part(rim, color)
		lens.rotation.x = PI / 2.0
		lens.position = Vector3(centre.x, centre.y, front)
		worn.add_child(lens)
	if centres.size() < 2:
		return
	var gap := absf(centres[0].x - centres[1].x) - rim.inner_radius * 2.0
	var bridge := BoxMesh.new()
	bridge.size = Vector3(maxf(gap, 0.0), radius * 0.2, radius * 0.2)
	var between := part(bridge, color)
	between.position = (centres[0] + centres[1]) / 2.0
	between.position.z = front
	worn.add_child(between)


# Aviators, bigger than the eyes. Two eyes close together push their lenses apart, so the
# lenses keep [constant AVIATOR_GAP] between them at the nose.
static func _add_aviators(
	worn: Node3D, centres: Array[Vector3], radius: float, front: float, color: Color
) -> void:
	var size := radius * AVIATOR_SIZE
	var middle := Vector3.ZERO
	for centre: Vector3 in centres:
		middle += centre / centres.size()
	var inner := 0.0
	for point: Vector2 in AVIATOR:
		inner = maxf(inner, -point.x * size)
	var lenses: Array[Vector3] = []
	for centre: Vector3 in centres:
		var side := 1.0 if centre.x >= middle.x or centres.size() < 2 else -1.0
		var lens := Vector3(centre.x, centre.y, front)
		if centres.size() > 1:
			var reach := absf(centre.x - middle.x) - radius * AVIATOR_GAP / 2.0
			lens.x += side * maxf(inner - reach, 0.0)
		var rim := part(_aviator_rim(size, radius * AVIATOR_RIM, side), color)
		rim.position = lens
		worn.add_child(rim)
		lenses.append(lens)
	if lenses.size() < 2:
		return
	var top := 0.0
	for point: Vector2 in AVIATOR:
		top = maxf(top, point.y * size)
	var bar := BoxMesh.new()
	var across := absf(lenses[0].x - lenses[1].x) - inner * 2.0 + radius * AVIATOR_RIM * 2.0
	bar.size = Vector3(maxf(across, 0.0), radius * BAR, radius * BAR)
	var bridge := part(bar, color)
	bridge.position = (lenses[0] + lenses[1]) / 2.0 + Vector3.UP * top * BRIDGE_HEIGHT
	worn.add_child(bridge)


# The rim of one aviator lens, [param size] eye radii to the outline's one, a flat band
# [param thickness] wide inside its outline, facing +z. [param side] is 1 for a lens on
# the right of the nose and -1 for one on the left. Both faces are drawn, as a mirrored
# lens turns its triangles round.
static func _aviator_rim(size: float, thickness: float, side: float) -> ArrayMesh:
	var outline := PackedVector2Array()
	var count := AVIATOR.size()
	for i: int in count:
		var before := AVIATOR[(i - 1 + count) % count]
		var start := AVIATOR[i]
		var end := AVIATOR[(i + 1) % count]
		var after := AVIATOR[(i + 2) % count]
		for step: int in AVIATOR_STEPS:
			var point := start.cubic_interpolate(end, before, after, float(step) / AVIATOR_STEPS)
			outline.append(Vector2(point.x * side, point.y) * size)
	var centroid := Vector2.ZERO
	for point: Vector2 in outline:
		centroid += point / outline.size()
	var inside := PackedVector2Array()
	for i: int in outline.size():
		var along := outline[(i + 1) % outline.size()] - outline[i - 1]
		var out := Vector2(along.y, -along.x).normalized()
		if out.dot(outline[i] - centroid) < 0.0:
			out = -out
		inside.append(outline[i] - out * thickness)
	var vertices := PackedVector3Array()
	for i: int in outline.size():
		var next := (i + 1) % outline.size()
		var quad: Array[Vector2] = [outline[i], outline[next], inside[next], inside[i]]
		for corners: Array in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
			for corner: int in corners:
				vertices.append(Vector3(quad[corner].x, quad[corner].y, 0.0))
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A node named [param named] that moves with [param portrait]'s head, whose space is the
## portrait's own as it stands now. It hangs from an eye, the one part of the head every
## portrait has.
static func on_head(portrait: AlienPortrait, named: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = named
	portrait.eyes[0].add_child(holder)
	holder.global_transform = portrait.global_transform
	return holder


## Each eye's centre in [param portrait]'s space.
static func eye_centres(portrait: AlienPortrait) -> Array[Vector3]:
	var centres: Array[Vector3] = []
	for eye: MeshInstance3D in portrait.eyes:
		centres.append(portrait.to_local(eye.global_position))
	return centres


## An eye's radius in [param portrait]'s space.
static func eye_radius(portrait: AlienPortrait) -> float:
	var eye := portrait.global_transform.affine_inverse() * portrait.eyes[0].global_transform
	return eye.basis.get_scale().x


## [param mesh] in [param color], lit as the portraits are.
static func part(mesh: Mesh, color: Color) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = AlienPortrait.BODY_SHADER
	material.set_shader_parameter(&"light_source", AlienPortrait.LIGHT_DIRECTION)
	material.set_shader_parameter(&"light_is_directional", true)
	material.set_shader_parameter(&"color", color)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	return piece
