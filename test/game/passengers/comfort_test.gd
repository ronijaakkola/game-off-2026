extends GdUnitTestSuite
## What the bus's comfort traits give everyone on board, and how it runs their ride clock.

const TRIP := 100.0
const FARE := 50.0

var _planet: Planet


func before_test() -> void:
	_planet = auto_free(Planet.new())


func test_the_time_dilation_cabin_slows_the_cabin_clock() -> void:
	var traits := BusTraits.new()
	assert_float(Comfort.from_traits(traits).cabin_clock).is_equal(1.0)
	traits.add(BusTraits.Type.TIME_DILATION)
	var comfort := Comfort.from_traits(traits)
	assert_float(comfort.cabin_clock).is_equal(Comfort.DILATION_CLOCK)
	assert_float(comfort.warmed().cabin_clock).is_equal(Comfort.DILATION_CLOCK)


func test_the_cabin_clock_slows_an_awake_ride() -> void:
	var passenger := _departed()
	var comfort := Comfort.new()
	comfort.cabin_clock = 0.5
	passenger.tick(TRIP, false, false, comfort)
	assert_float(passenger.ride.clock).is_equal_approx(TRIP * 0.5, 0.001)


func test_the_cabin_clock_and_sleep_slow_the_ride_together() -> void:
	var passenger := _departed()
	var comfort := Comfort.new()
	comfort.sleep_min = 1000.0
	comfort.sleep_max = 1000.0
	comfort.sleep_clock = 0.25
	comfort.cabin_clock = 0.5
	passenger.tick(Passenger.BOARDING_SECONDS, false, false, comfort)
	passenger.tick(0.1, false, false, comfort)
	assert_bool(passenger.asleep).is_true()
	var before := passenger.ride.clock
	passenger.tick(8.0, false, false, comfort)
	assert_float(passenger.ride.clock - before).is_equal_approx(8.0 * 0.125, 0.001)


# A passenger with no needs or idle lines, so they doze off as soon as they can, whose bus
# has left.
func _departed() -> Passenger:
	var kind := PassengerType.new()
	kind.idle_lines = []
	kind.sleep_lines = ["Sleeping..."]
	var passenger := Passenger.new(kind, _planet, TRIP, FARE)
	passenger.depart()
	return passenger
