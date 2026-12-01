extends GdUnitTestSuite
## The bus model's exhaust: how its cones grow past the bare bus's top speed.

const BUS_MESH := preload("res://game/bus/models/bus.glb")

var _model: BusModel
var _left: MeshInstance3D
var _right: MeshInstance3D


func before_test() -> void:
	_model = auto_free(BusModel.new()) as BusModel
	_model.add_child(BUS_MESH.instantiate())
	add_child(_model)
	_left = _model.find_child("LeftThrusterGlow", true, false) as MeshInstance3D
	_right = _model.find_child("RightThrusterGlow", true, false) as MeshInstance3D


func test_at_the_bare_top_speed_the_cones_keep_their_own_size() -> void:
	_model.thrust = 1.0
	for cone: MeshInstance3D in [_left, _right]:
		assert_that(cone.scale).is_equal(Vector3.ONE)


func test_past_the_bare_top_speed_each_cone_grows_longer_and_a_little_wider() -> void:
	_model.thrust = 1.0
	# Speed 3.
	_model.surge = 1.3
	for cone: MeshInstance3D in [_left, _right]:
		assert_float(cone.scale.z).is_equal_approx(1.6, 0.001)
		assert_float(cone.scale.x).is_equal_approx(1.15, 0.001)
		assert_float(cone.scale.y).is_equal_approx(1.15, 0.001)


func test_each_cone_grows_on_its_own_nozzle() -> void:
	var nozzles: Array[Vector3] = [_left.position, _right.position]
	_model.thrust = 1.0
	_model.surge = 2.0
	assert_float(nozzles[0].x).is_equal_approx(-nozzles[1].x, 0.001)
	assert_that(_left.position).is_equal(nozzles[0])
	assert_that(_right.position).is_equal(nozzles[1])


func test_the_cones_stop_growing_at_the_most_they_show() -> void:
	_model.thrust = 1.0
	_model.surge = 10.0
	assert_float(_model.surge).is_equal(BusModel.MAX_SURGE)
	_model.surge = 0.5
	assert_float(_model.surge).is_equal(1.0)
