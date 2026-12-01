extends Node3D
## One bus per top speed the game can reach, each in its own lane flying at that speed, its
## exhaust stretched by how far past the bare bus's top speed it goes, seen from the game
## camera's angle, to compare them (F6) or capture them. Each lane's label names what takes
## it there. With `still` after `--`, the buses hold still side by side and the camera comes
## close, to look at the exhaust alone: `-- still`. With `boost`, one bus with Speed 3 runs
## through a trip over and over, the camera following it: it charges and leaves, gets a
## Slipstream burst, flies through a planet's pull, whose Slingshot boost then fades, and
## brakes to a stop, so the exhaust grows and shrinks as it would in the game: `-- boost`.

## The bare bus's top speed, `FrameshiftBus.max_speed`.
const BASE_SPEED := 1.2
## Each lane's top speed as a share of the bare bus's, by what takes it there: Speed steps
## +10 % each, Asteroid surfing +20 %, Slingshot +40 %, Slipstream +50 %.
const LANES: Dictionary[String, float] = {
	"Bare bus": 1.0,
	"Speed 1": 1.1,
	"Speed 2": 1.2,
	"Speed 3": 1.3,
	"Speed 3 + surfing": 1.5,
	"Speed 3 + Slingshot": 1.7,
	"Speed 3 + Slipstream": 1.8,
	"Speed 3 + Slingshot + Slipstream": 2.2,
}
const BUS_SCENE := preload("res://game/bus/models/bus.glb")
## How far apart the lanes are.
const LANE_GAP := 1.3
## With `still`, how far apart the buses stand across and how far the rows are.
const STILL_GAP := Vector2(2.2, 3.2)
## How far the game camera looks down, from level.
const CAMERA_PITCH := deg_to_rad(38.0)
## Where each lane starts and ends along its length; a bus past the end starts over.
const START_X := -4.0
const END_X := 10.0
## Where the light that shades the buses is.
const LIGHT := Vector3(-20.0, 10.0, -30.0)
## With `boost`, speed gained or lost per second, `FrameshiftBus.acceleration`.
const ACCELERATION := 1.6
## With `boost`, the trip: from each second on, what happens and how many percent above the
## bare bus's top speed the bus may fly, or -1 for a stop. The Slingshot's fade is worked
## out between its two steps, over `Slingshot.FADE_SECONDS`.
const TRIP: Array[Array] = [
	[0.0, "Charging", -1.0],
	[1.5, "Speed 3", 30.0],
	[4.5, "Speed 3 + Slipstream", 30.0 + GadgetEffects.SLIPSTREAM_PERCENT],
	[4.5 + GadgetEffects.SLIPSTREAM_SECONDS, "Speed 3", 30.0],
	[8.5, "Speed 3 + Slingshot, in a pull", 30.0 + Slingshot.BOOST],
	[10.0, "Speed 3 + Slingshot, fading", 30.0 + Slingshot.BOOST],
	[10.0 + Slingshot.FADE_SECONDS, "Braking to a stop", -1.0],
	[19.0, "", -1.0],
]

var _models: Array[BusModel] = []
var _trails: Array[ThrusterTrail] = []
# Trails left behind as their bus started over, fading out, and where each one's head is.
var _fading: Array[ThrusterTrail] = []
var _fading_heads: Array[Vector3] = []
var _still := false
var _boost := false
# With `boost`: seconds into the trip, and how fast the bus flies.
var _time := 0.0
var _speed := 0.0
var _caption: Label
# What carries the bus along, as the bus carries its model: the model's float moves the
# model itself.
var _carrier: Node3D


func _ready() -> void:
	_still = "still" in OS.get_cmdline_user_args()
	_boost = "boost" in OS.get_cmdline_user_args()
	if _boost:
		_start_trip()
		return
	var lane := 0
	for label: String in LANES:
		var model := BusModel.new()
		var mesh := BUS_SCENE.instantiate() as Node3D
		mesh.position.y = -0.175
		model.add_child(mesh)
		add_child(model)
		model.light_source = LIGHT
		model.thrust = 1.0
		model.surge = LANES[label]
		var text := Label3D.new()
		text.font_size = 40
		text.pixel_size = 0.008
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		if _still:
			# Two rows of four, flying away from the camera, so the exhaust faces it.
			var at := Vector3(
				(lane % 4 - 1.5) * STILL_GAP.x, 0.0, (floori(lane / 4.0) - 0.5) * STILL_GAP.y
			)
			model.position = at
			model.rotation.y = PI
			text.text = "%s\n×%.1f" % [label.replace(" + ", "\n+ "), LANES[label]]
			text.font_size = 30
			text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			text.position = at + Vector3(0.0, 0.0, 0.7)
		else:
			var z := (lane - (LANES.size() - 1) * 0.5) * LANE_GAP
			# Staggered, so they don't all start over at once.
			model.position = Vector3(lerpf(START_X, END_X, fposmod(lane * 0.37, 1.0)), 0.0, z)
			model.rotation.y = PI * 0.5
			text.text = "%s  ×%.1f" % [label, LANES[label]]
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			text.position = Vector3(START_X - 0.6, 0.0, z)
		add_child(text)
		_models.append(model)
		_trails.append(_new_trail())
		lane += 1
	var camera := %Camera as Camera3D
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.8 if _still else 12.5
	# Tipped as far as the game camera (CameraRig in solar_system.tscn), without its turn.
	var angle := Basis(Vector3.RIGHT, -CAMERA_PITCH)
	var center := Vector3(0.0, 0.0, 0.9) if _still else Vector3(0.0, 0.0, 0.3)
	camera.global_transform = Transform3D(angle, center + angle.z * 30.0)


func _process(delta: float) -> void:
	if _boost:
		_fly_trip(delta)
	else:
		_fly_lanes(delta)
	for i: int in range(_fading.size() - 1, -1, -1):
		_fading[i].advance(_fading_heads[i], 0.0, delta)
		if _fading[i].is_empty():
			_fading[i].queue_free()
			_fading.remove_at(i)
			_fading_heads.remove_at(i)


func _fly_lanes(delta: float) -> void:
	for i: int in _models.size():
		var model := _models[i]
		var share := model.surge
		if not _still:
			model.position.x += BASE_SPEED * share * delta
			if model.position.x > END_X:
				_fading.append(_trails[i])
				_fading_heads.append(model.global_transform * FrameshiftBus.TRAIL_START)
				_trails[i] = _new_trail()
				model.position.x = START_X
		var head := model.global_transform * FrameshiftBus.TRAIL_START
		_trails[i].advance(head, 1.0, delta, share)


func _start_trip() -> void:
	var model := BusModel.new()
	var mesh := BUS_SCENE.instantiate() as Node3D
	mesh.position.y = -0.175
	model.add_child(mesh)
	_carrier = Node3D.new()
	add_child(_carrier)
	_carrier.add_child(model)
	model.light_source = LIGHT
	# Away from the camera and to the right, so both the cones' length and width show.
	_carrier.rotation.y = PI * 0.75
	_models.append(model)
	_trails.append(_new_trail())
	var layer := CanvasLayer.new()
	add_child(layer)
	_caption = Label.new()
	_caption.position = Vector2(24.0, 24.0)
	_caption.add_theme_font_size_override(&"font_size", 28)
	layer.add_child(_caption)
	var camera := %Camera as Camera3D
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0


# Moves the trip [param delta] seconds on, as the bus would fly it, and starts it over at
# its end.
func _fly_trip(delta: float) -> void:
	_time += delta
	if _time >= TRIP[-1][0]:
		_time = 0.0
		_speed = 0.0
		_fading.append(_trails[0])
		_fading_heads.append(_carrier.global_transform * FrameshiftBus.TRAIL_START)
		_trails[0] = _new_trail()
		_carrier.position = Vector3.ZERO
	var step := 0
	while _time >= TRIP[step + 1][0]:
		step += 1
	var percent: float = TRIP[step][2]
	if TRIP[step][1].ends_with("fading"):
		var faded: float = (_time - TRIP[step][0]) / Slingshot.FADE_SECONDS
		percent = lerpf(percent, 30.0, faded)
	var limit := BASE_SPEED * (1.0 + percent / 100.0) if percent >= 0.0 else 0.0
	_speed = move_toward(_speed, limit, ACCELERATION * delta)
	var model := _models[0]
	var charging := step == 0
	var flying := not charging and (limit > 0.0 or _speed > 0.0)
	var charge := clampf(_time / TRIP[1][0], 0.0, 1.0) if charging else 0.0
	var share := maxf(_speed / BASE_SPEED, 1.0) if flying else 1.0
	model.animate(delta, not flying, charge, 0.0, 1.0 if flying else charge, share)
	_carrier.position += _carrier.global_basis.z * _speed * delta
	var burn := model.thrust if flying else 0.0
	var head := _carrier.global_transform * FrameshiftBus.TRAIL_START
	_trails[0].advance(head, burn, delta, share)
	var stage: String = TRIP[step][1] if flying or charging else "Docked"
	_caption.text = "%s\n×%.2f the bare bus's top speed" % [stage, _speed / BASE_SPEED]
	var angle := Basis(Vector3.RIGHT, -CAMERA_PITCH)
	(%Camera as Camera3D).global_transform = Transform3D(angle, _carrier.position + angle.z * 30.0)


func _new_trail() -> ThrusterTrail:
	var trail := ThrusterTrail.new()
	add_child(trail)
	return trail
