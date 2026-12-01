class_name PortraitWear
extends RefCounted
## What an [AlienPortrait] wears that its model doesn't have, such as glasses, built from
## plain shapes in the portraits' two-tone light, as a passenger's food is. Each piece hangs
## from the head, so it sways, nods and leans with it.

## Round rims, and the hexagons of the frames Henna wears.
const ROUND := 32
const HEXAGON := 6
## A lens's rim, inside and outside, in eye radii, and how far in front of the eye it sits.
const RIM := Vector2(1.12, 1.38)
const RIM_FORWARD := 0.45


## Puts glasses in [param color] on [param portrait], already in the tree: a rim with
## [param sides] in front of each eye and a bridge between them. Two eyes close together
## share the rim between them.
static func add_glasses(portrait: AlienPortrait, color: Color, sides := ROUND) -> void:
	var worn := on_head(portrait, "Glasses")
	var radius := eye_radius(portrait)
	var centres := eye_centres(portrait)
	var front := centres[0].z
	for centre: Vector3 in centres:
		front = maxf(front, centre.z)
	front += radius * RIM_FORWARD
	var outer := radius * RIM.y
	if centres.size() > 1:
		outer = minf(outer, absf(centres[0].x - centres[1].x) / 2.0 + radius * 0.06)
	var rim := TorusMesh.new()
	rim.inner_radius = outer - radius * (RIM.y - RIM.x)
	rim.outer_radius = outer
	rim.rings = sides
	rim.ring_segments = 8
	for centre: Vector3 in centres:
		var lens := part(rim, color)
		# Stood up to face the camera, and turned half a side about its own axis first, so a
		# hexagon is flat on top, as frames are.
		lens.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI / sides)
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
