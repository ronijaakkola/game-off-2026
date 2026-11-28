extends GdUnitTestSuite
## A goal to get the bus to a spot in open space, told where the bus is: in the spot under
## its own power, flying or not, it is met; pulled through it by a tow, it isn't.

const BUS := preload("res://game/bus/bus.tscn")
const SPOT := Vector3(4.0, 0.0, -2.0)

var _bus: FrameshiftBus
var _goal: SpotGoal


func before_test() -> void:
	_bus = auto_free(BUS.instantiate()) as FrameshiftBus
	_bus.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_bus)
	_goal = SpotGoal.new("Find it", SPOT, 1.0, _bus)


func test_in_the_spot_flying_or_not_meets_it() -> void:
	_goal.bus_moved(SPOT + Vector3.RIGHT * 2.0, [], true)
	assert_bool(_goal.is_active()).is_true()

	_goal.bus_moved(SPOT + Vector3.RIGHT * 0.5, [], true)

	assert_bool(_goal.is_met()).is_true()


func test_a_tow_through_the_spot_counts_for_nothing() -> void:
	_bus.tow_to(auto_free(Planet.new()) as Planet)

	_goal.bus_moved(SPOT, [], true)

	assert_bool(_goal.is_active()).is_true()
