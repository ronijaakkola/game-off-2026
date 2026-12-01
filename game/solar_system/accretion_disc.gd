class_name AccretionDisc
extends MeshInstance3D
## The disc of matter round a black hole (accretion_disc.gdshader), which turns slowly and
## holds where it is under Reduce motion.

## Radians a second the disc turns.
@export_range(0.0, 2.0, 0.01) var turn_speed := 0.12

# How far it has turned, in radians.
var _turn := 0.0


func _process(delta: float) -> void:
	if Settings.reduce_motion:
		return
	_turn = fmod(_turn + turn_speed * delta, TAU)
	var material := get_surface_override_material(0) as ShaderMaterial
	material.set_shader_parameter(&"turn", _turn)
