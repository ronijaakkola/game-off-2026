extends Node
## The game in Lyra, docked at Brume with the Warp gate upgrade and the credits to move the gates:
## the player picks the gate's other end, with a ghost gate beside Cinder and Janus and the
## pointer on Cinder, and the notice warns that Lyra's own pair, between Hither and Yon, will
## be removed. With "built" after `--`, the pair has moved to Brume and Cinder, Cinder's gate
## a quarter turn round from its stargate, and the station's row offers the warp:
## `capture <this scene> -- built`. With "cooldown", the next move still waits, and the
## station's row counts down: `-- cooldown`. With "hint", the warp gate feature hint shows
## on the row, as the debug panel's Hints card shows it: `-- hint`. With "short", the
## player holds 736 credits and the row says, in red, that they are short: `-- short`.

## How far the camera stands over the star, to see the whole system.
const DISTANCE := 48.0


# Before the solar system's own, so it starts the run in Lyra.
func _enter_tree() -> void:
	var bus := find_child("Bus") as FrameshiftBus
	bus.start_planet = find_child("Brume") as Planet


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	var bus := find_child("Bus") as FrameshiftBus
	var brume := find_child("Brume") as Planet
	var cinder := find_child("Cinder") as Planet
	var mover := find_child("GateMover") as GateMover
	var ledger := (find_child("ResearchLab") as ResearchLab).ledger
	bus.get_stats().get_traits().add(BusTraits.Type.GATE_MOVER)
	ledger.credits = 736 if "short" in args else 2500
	var rig := find_child("CameraRig") as CameraRig
	rig.set_distance(DISTANCE)
	rig.move_to((find_child("StarMap") as StarMap).get_current().global_position)
	if "built" in args:
		var by_name: Dictionary[String, Planet] = {"Brume": brume, "Cinder": cinder}
		mover.load_save({"pairs": [["Brume", "Cinder"]]}, by_name)
		return
	if "cooldown" in args:
		mover.load_save({"pairs": [], "cooldown": 102.0}, {})
		return
	if "short" in args:
		return
	if "hint" in args:
		await get_tree().create_timer(1.0).timeout
		(find_child("FeatureHints") as FeatureHints)._debug_show(&"gate_mover")
		return
	await get_tree().create_timer(0.5).timeout
	mover.pick_from(brume)
	await get_tree().create_timer(0.5).timeout
	var camera := get_viewport().get_camera_3d()
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position(cinder.get_body_global_position())
	motion.global_position = motion.position
	get_viewport().warp_mouse(motion.position)
	get_viewport().push_input(motion, true)
