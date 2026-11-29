class_name BlackHoleLens
extends ColorRect
## Bends the 3D picture round a black hole (black_hole_lens.gdshader): a square on screen,
## kept over [member hole] and sized to reach [member reach] from it, under the HUD. It
## shows only while the hole does.

## The black hole's dark sphere.
@export var hole: Node3D
## The sphere's radius, and how far from its centre the bending reaches, in world units.
@export_range(0.1, 20.0, 0.1) var hole_radius := 1.0
@export_range(0.1, 50.0, 0.1) var reach := 9.0
## How hard the light bends. 0 leaves the picture as it is.
@export_range(0.0, 10.0, 0.1) var strength := 3.0


func _ready() -> void:
	process_priority = FrameOrder.AFTER_CAMERA


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var center := hole.global_position
	visible = camera and hole.is_visible_in_tree() and not camera.is_position_behind(center)
	if not visible:
		return
	# Sized from a second point, so it holds at any zoom and window shape.
	var middle := camera.unproject_position(center)
	# As big as the hole is now, while it grows in on the star chart.
	var grown := hole.global_basis.get_scale().x
	var edge := camera.unproject_position(center + camera.global_basis.x * reach * grown)
	size = Vector2.ONE * middle.distance_to(edge) * 2.0
	position = middle - size * 0.5
	ShaderValues.show(material as ShaderMaterial, &"hole_radius", hole_radius / reach)
	ShaderValues.show(material as ShaderMaterial, &"strength", strength)
