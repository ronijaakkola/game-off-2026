class_name AccretionDisc
extends MeshInstance3D
## The disc of matter round a black hole (accretion_disc.gdshader), which turns slowly and
## holds still under Reduce motion.


func _process(_delta: float) -> void:
	var material := get_surface_override_material(0) as ShaderMaterial
	ShaderValues.show(material, &"motion", 0.0 if Settings.reduce_motion else 1.0)
