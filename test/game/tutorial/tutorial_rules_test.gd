extends GdUnitTestSuite
## What the tutorial's rules hold the game to: the passenger pays the tutorial's fare
## however they rate the ride, the stars the ride's timing adds as they arrive included.


func test_the_fare_holds_when_arriving_on_time_lifts_the_rating_to_a_tip() -> void:
	var passenger := Passenger.new(PassengerType.new(), auto_free(Planet.new()), 100.0, 10.0)
	# Three stars on the way, four once arriving on time adds to it.
	passenger.happiness = 65.0
	assert_float(passenger.get_rating()).is_equal(3.0)

	TutorialRules.new(null).hold_fare(passenger)
	passenger.arrive()

	assert_float(passenger.get_rating()).is_equal(4.0)
	assert_int(passenger.get_payout()).is_equal(roundi(TutorialRules.FARE))
