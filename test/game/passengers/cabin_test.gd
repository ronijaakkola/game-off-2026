extends GdUnitTestSuite
## Boarding, picking up, amenities and getting off, through Cabin's public calls.

# Where a passenger starts the ride on a bare bus.
const START := Passenger.BASE_HAPPINESS

var _cabin: Cabin
var _home: Planet
var _away: Planet


func before_test() -> void:
	_cabin = auto_free(Cabin.new())
	add_child(_cabin)
	_home = auto_free(Planet.new())
	_away = auto_free(Planet.new())
	# In the tree, so a WaitingPassengers can measure the distance between them.
	add_child(_home)
	add_child(_away)


func test_boards_until_the_seats_are_full() -> void:
	_cabin.seats = 2
	assert_bool(_cabin.board(_passenger(_away))).is_true()
	assert_bool(_cabin.board(_passenger(_away))).is_true()
	assert_bool(_cabin.board(_passenger(_away))).is_false()
	assert_int(_cabin.get_passengers().size()).is_equal(2)


func test_they_take_their_seat_at_the_target_and_the_ride_starts_when_the_bus_leaves() -> void:
	var passenger := _passenger(_away)
	_cabin.board(passenger)
	assert_float(passenger.happiness).is_equal(START)
	passenger.tick(passenger.ride.expected_seconds * 2.0, true)
	assert_float(passenger.happiness).is_equal(START)

	_cabin.docked = false
	passenger.tick(passenger.ride.trip_seconds, false)
	assert_float(passenger.happiness).is_equal(START)
	passenger.tick(passenger.ride.expected_seconds, false)

	assert_float(passenger.happiness).is_less(START)


func test_comfort_added_at_the_stop_counts_for_those_who_just_boarded() -> void:
	var stats := BusStats.new()
	_cabin.follow(stats)
	var riding := _passenger(_away)
	_cabin.board(riding)
	_cabin.docked = false
	_cabin.docked = true
	var boarding := _passenger(_away)
	_cabin.board(boarding)

	stats.get_traits().add(BusTraits.Type.ENTERTAINMENT_SYSTEM)

	assert_float(boarding.happiness).is_equal(START + Comfort.ENTERTAINMENT_BONUS)
	assert_float(riding.happiness).is_equal(START)


func test_boarding_on_the_frame_the_bus_arrives_still_holds_happiness() -> void:
	# On the frame the bus docks, docked is still false from before it moved.
	_cabin.docked = false
	var passenger := _passenger(_away)
	_cabin.board(passenger)
	passenger.tick(0.1, false)
	_cabin.docked = true
	passenger.tick(10.0, true)

	assert_float(passenger.happiness).is_equal(START)


func test_happiness_holds_while_the_bus_parks() -> void:
	var passenger := _passenger(_away)
	_cabin.board(passenger)
	_cabin.docked = false
	_cabin.parking = true
	passenger.happiness = 30.0
	_cabin._process(10.0)

	assert_float(passenger.happiness).is_equal(30.0)


func test_a_kick_costs_nobody_left_on_board() -> void:
	_cabin.follow(_airlock_stats())
	var kicked := _passenger(_away)
	var staying := _passenger(_away)
	_cabin.board(kicked)
	_cabin.board(staying)

	assert_bool(_cabin.kick(kicked)).is_true()

	assert_float(staying.happiness).is_equal(START)
	assert_float(kicked.happiness).is_equal(START)


func test_the_player_kicks_nobody_off_without_an_airlock() -> void:
	var stats := BusStats.new()
	_cabin.follow(stats)
	var passenger := _passenger(_away)
	_cabin.board(passenger)

	assert_bool(_cabin.can_kick(passenger)).is_false()
	assert_bool(_cabin.kick(passenger)).is_false()
	assert_array(_cabin.get_passengers()).contains([passenger])

	stats.get_traits().add(BusTraits.Type.AIRLOCK)
	assert_bool(_cabin.kick(passenger)).is_true()


func test_the_player_never_kicks_the_boss_off() -> void:
	_cabin.follow(_airlock_stats())
	var boss := BossPassenger.create(_away)
	_cabin.board(boss)

	assert_bool(_cabin.can_kick(boss)).is_false()
	assert_bool(_cabin.kick(boss)).is_false()
	assert_array(_cabin.get_passengers()).contains([boss])


func test_making_room_needs_no_airlock() -> void:
	var kicked := _passenger(_away)
	var staying := _passenger(_away)
	_cabin.board(kicked)
	_cabin.board(staying)

	assert_bool(_cabin.kick(kicked, true)).is_true()

	assert_array(_cabin.get_passengers()).not_contains([kicked])
	assert_array(_cabin.get_passengers()).contains([staying])


func test_following_other_stats_stops_following_the_first() -> void:
	var first := BusStats.new()
	var second := BusStats.new()
	_cabin.follow(first)
	_cabin.follow(second)

	first.get_traits().add(BusTraits.Type.GAMING_SYSTEM)
	assert_float(_cabin.comfort.bonus).is_equal(0.0)
	second.get_traits().add(BusTraits.Type.GAMING_SYSTEM)
	assert_float(_cabin.comfort.bonus).is_equal(Comfort.GAMING_BONUS)


func test_every_upgrade_lifts_everyone_as_a_better_bus_up_to_its_most() -> void:
	var stats := BusStats.new()
	var research := Research.new(stats)
	_cabin.follow(stats)
	var passenger := _passenger(_away)
	_cabin.board(passenger)

	research.research(Upgrade.new())
	assert_float(_cabin.comfort.bonus).is_equal(_cabin.quality_per_upgrade)
	assert_bool(_cabin.comfort.perks.has("Bus quality")).is_true()
	assert_float(passenger.happiness).is_equal(START + _cabin.quality_per_upgrade)

	for i: int in ceili(_cabin.quality_max / _cabin.quality_per_upgrade) + 2:
		research.research(Upgrade.new())
	assert_float(_cabin.comfort.bonus).is_equal(_cabin.quality_max)


func test_comfort_follows_the_bus_s_traits() -> void:
	var stats := BusStats.new()
	_cabin.follow(stats)
	assert_float(_cabin.comfort.bonus).is_equal(0.0)
	assert_bool(_cabin.comfort.can_sleep()).is_false()

	stats.get_traits().add(BusTraits.Type.GAMING_SYSTEM)
	stats.get_traits().add(BusTraits.Type.PILLOWS)

	assert_float(_cabin.comfort.bonus).is_equal(Comfort.GAMING_BONUS)
	assert_float(_cabin.comfort.sleep_max).is_equal(Comfort.PILLOW_NAP_MAX)

	stats.get_traits().add(BusTraits.Type.SLEEPING_PODS)

	assert_float(_cabin.comfort.sleep_max).is_equal(Comfort.POD_SLEEP_MAX)
	assert_float(_cabin.comfort.sleep_clock).is_equal(Comfort.POD_CLOCK)


func test_only_passengers_going_there_get_off_and_pay() -> void:
	var going := _passenger(_away)
	var staying := _passenger(_home)
	_cabin.board(going)
	_cabin.board(staying)
	monitor_signals(_cabin)

	_cabin.stop_at(_away)

	# They pay by where arriving early leaves them.
	assert_float(going.happiness).is_equal(START + RideProgress.ON_TIME_BONUS)
	assert_array(_cabin.get_passengers()).contains_exactly([staying])
	await assert_signal(_cabin).is_emitted("delivered", [going, going.get_payout()])


func test_everyone_going_there_is_announced_before_the_first_gets_off() -> void:
	var first := _passenger(_away)
	var staying := _passenger(_home)
	var second := _passenger(_away)
	for passenger: Passenger in [first, staying, second]:
		_cabin.board(passenger)
	var events: Array[String] = []
	_cabin.getting_off.connect(
		func(p: Passenger) -> void: events.append("leaving %d" % [first, second].find(p))
	)
	_cabin.delivered.connect(
		func(p: Passenger, _paid: int) -> void: events.append("off %d" % [first, second].find(p))
	)

	_cabin.stop_at(_away)

	assert_array(events).contains_exactly(["leaving 0", "leaving 1", "off 0"])


func test_a_stop_lets_off_then_boards_those_picked_up_one_at_a_time() -> void:
	_cabin.step_seconds = 0.2
	_cabin.seats = 3
	_cabin.board(_passenger(_away))
	_cabin.board(_passenger(_away))
	_cabin.board(_passenger(_home))
	var events: Array[String] = []
	_cabin.delivered.connect(func(_p: Passenger, _paid: int) -> void: events.append("off"))
	_cabin.boarded.connect(func(_p: Passenger) -> void: events.append("on"))
	_cabin.unloaded.connect(func() -> void: events.append("unloaded"))

	_cabin.stop_at(_away)
	# Picked up while the others are still getting off, so they get on after them.
	assert_bool(_cabin.pick_up(_passenger(_home))).is_true()

	# The first gets off at once, the rest one step apart.
	assert_array(events).contains_exactly(["off"])
	assert_bool(_cabin.is_stopping()).is_true()
	await await_millis(300)
	assert_array(events).contains_exactly(["off", "off"])
	await assert_signal(_cabin).wait_until(2000).is_emitted("stop_finished")
	assert_array(events).contains_exactly(["off", "off", "unloaded", "on"])
	assert_int(_cabin.get_passengers().size()).is_equal(2)
	assert_bool(_cabin.is_stopping()).is_false()


func test_a_stop_with_nobody_getting_off_or_on_is_over_at_once() -> void:
	_cabin.board(_passenger(_home))
	var finished := [false]
	_cabin.stop_finished.connect(func() -> void: finished[0] = true)

	_cabin.stop_at(_away)

	assert_bool(finished[0]).is_true()
	assert_bool(_cabin.is_stopping()).is_false()


func test_picks_up_only_while_a_seat_is_free_for_them() -> void:
	_cabin.seats = 2
	_cabin.board(_passenger(_away))
	var picked := _passenger(_away)

	assert_bool(_cabin.pick_up(picked)).is_true()
	# The last seat is theirs while they get on.
	assert_int(_cabin.get_free_seats()).is_equal(0)
	assert_bool(_cabin.pick_up(_passenger(_away))).is_false()
	assert_array(_cabin.get_passengers()).contains([picked])


func test_the_seats_follow_the_bus_stat_and_cutting_them_leaves_passengers_on_board() -> void:
	_cabin.seats = 2
	var stats := BusStats.new()

	_cabin.follow(stats)
	assert_float(stats.get_stat(BusStats.Type.SEATS).base).is_equal(2.0)

	stats.add_modifier(_seat_change(1.0))
	assert_int(_cabin.seats).is_equal(3)
	for i: int in 3:
		assert_bool(_cabin.board(_passenger(_away))).is_true()

	stats.add_modifier(_seat_change(-2.0))
	assert_int(_cabin.seats).is_equal(1)
	assert_int(_cabin.get_passengers().size()).is_equal(3)
	assert_int(_cabin.get_free_seats()).is_equal(0)
	assert_bool(_cabin.board(_passenger(_away))).is_false()


func test_someone_picked_up_still_gets_on_after_their_seat_is_cut() -> void:
	_cabin.step_seconds = 0.1
	_cabin.seats = 2
	var stats := BusStats.new()
	_cabin.follow(stats)
	_cabin.board(_passenger(_away))
	_cabin.board(_passenger(_home))
	# The first gets off at once, which frees a seat to pick someone up into.
	_cabin.stop_at(_away)
	var picked := _passenger(_home)
	assert_bool(_cabin.pick_up(picked)).is_true()

	stats.add_modifier(_seat_change(-1.0))

	await assert_signal(_cabin).wait_until(2000).is_emitted("stop_finished")
	assert_array(_cabin.get_passengers()).contains([picked])


func test_a_dispenser_serves_one_at_a_time_while_the_next_waits() -> void:
	var dispenser := _dispenser(1)
	_cabin.amenities = [dispenser]
	var first := _passenger(_away, 0.1)
	var second := _passenger(_away, 0.1)
	_cabin.board(first)
	_cabin.board(second)
	_cabin.docked = false
	_cabin._process(0.2)

	assert_str(first.activity).is_equal("Getting a snack from the dispenser")
	assert_str(second.activity).is_equal(dispenser.waiting_line)
	_run(dispenser.seconds)
	assert_object(first.request).is_null()
	assert_str(second.activity).is_equal("Getting a snack from the dispenser")
	_run(dispenser.seconds)
	assert_object(second.request).is_null()


func test_robots_serve_several_at_once() -> void:
	_cabin.seats = 5
	_cabin.amenities = [_dispenser(3)]
	var passengers: Array[Passenger] = []
	for i: int in 3:
		passengers.append(_passenger(_away, 0.1))
		_cabin.board(passengers[i])
	_cabin.docked = false
	_run(4.3)

	for passenger: Passenger in passengers:
		assert_object(passenger.request).is_null()


func test_the_player_s_hold_serves_by_hand_and_speeds_up_an_amenity() -> void:
	var passenger := _passenger(_away, 0.1)
	_cabin.board(passenger)
	_cabin.docked = false
	_cabin._process(0.2)
	_cabin.hold_serve(passenger, true)
	_cabin._process(Cabin.HAND_SECONDS * 0.5)
	assert_float(passenger.serving).is_equal_approx(0.5, 0.001)
	_cabin.hold_serve(passenger, false)
	_cabin._process(Cabin.HAND_SECONDS)
	assert_float(passenger.serving).is_equal_approx(0.5, 0.001)

	_cabin.amenities = [_dispenser(1)]
	_cabin.hold_serve(passenger, true)
	# Alone, either would take longer to fill the other half.
	_cabin._process(Cabin.HAND_SECONDS * 0.4)
	assert_object(passenger.request).is_null()


func test_a_hold_ends_with_the_request_it_served() -> void:
	var passenger := _passenger(_away, 0.1)
	_cabin.board(passenger)
	_cabin.docked = false
	_cabin._process(0.2)
	# Never let go, as when the button hides under the pointer.
	_cabin.hold_serve(passenger, true)
	_run(Cabin.HAND_SECONDS + 0.1)
	assert_object(passenger.request).is_null()

	passenger.request = passenger.type.needs[0]
	_run(1.0)
	assert_float(passenger.serving).is_equal(0.0)


func test_a_served_request_tells_who_served_it_and_how_long_it_waited() -> void:
	var served: Array[Array] = []
	_cabin.request_served.connect(
		func(_p: Passenger, server: RequestServing.Server, waited: float) -> void:
			served.append([server, waited])
	)
	var passenger := _passenger(_away, 0.1)
	_cabin.board(passenger)
	_cabin.docked = false
	_cabin._process(0.2)
	_cabin._process(2.0)
	_cabin.hold_serve(passenger, true)
	_run(Cabin.HAND_SECONDS + 0.1)

	assert_array(served).has_size(1)
	assert_int(served[0][0]).is_equal(RequestServing.Server.PLAYER)
	assert_float(served[0][1]).is_greater(2.0)

	passenger.request = passenger.type.needs[0]
	_cabin.docked = true
	_run(RequestServing.STATION_SECONDS + 0.1)
	assert_array(served).has_size(2)
	assert_int(served[1][0]).is_equal(RequestServing.Server.STATION)


func test_a_passenger_kicked_with_a_request_open_left_it_open() -> void:
	_cabin.follow(_airlock_stats())
	var left: Array[Passenger] = []
	_cabin.request_left_open.connect(func(p: Passenger) -> void: left.append(p))
	var passenger := _passenger(_away, 0.1)
	_cabin.board(passenger)
	_cabin.docked = false
	_cabin._process(0.2)
	_cabin._process(1.0)
	assert_object(passenger.request).is_not_null()

	_cabin.kick(passenger)

	assert_array(left).contains_exactly([passenger])


func test_amenities_follow_the_bus_s_traits() -> void:
	var stats := BusStats.new()
	_cabin.follow(stats)
	assert_array(_cabin.amenities).is_empty()

	stats.get_traits().add(BusTraits.Type.FOOD_DISPENSER)
	stats.get_traits().add(BusTraits.Type.SERVING_ROBOTS)

	assert_array(_cabin.amenities).contains_exactly([Cabin.SERVING_ROBOTS, Cabin.FOOD_DISPENSER])
	stats.add_modifier(
		StatModifier.new(BusStats.Type.PORTION_SIZE, StatModifier.Kind.PERCENT, 50.0)
	)
	assert_float(_cabin.portion).is_equal(1.5)


# Runs the cabin for [param seconds], a frame at a time.
func _run(seconds: float) -> void:
	for i: int in ceili(seconds / 0.05):
		_cabin._process(0.05)


# A food amenity that serves [param capacity] passengers at a time, each in 4 s.
func _dispenser(capacity: int) -> Amenity:
	var dispenser := Amenity.new()
	dispenser.line = "Getting %s from the dispenser"
	dispenser.waiting_line = "Waiting for the dispenser"
	dispenser.seconds = 4.0
	dispenser.capacity = capacity
	return dispenser


# A passenger to [param to] whose one need, a snack, asks after [param need_after] seconds.
func _passenger(to: Planet, need_after := 1000.0) -> Passenger:
	var snack := Need.new()
	snack.id = &"snack"
	snack.food = true
	snack.item = "a snack"
	snack.min_interval = need_after
	snack.max_interval = need_after
	var kind := PassengerType.new()
	kind.needs = [snack]
	return Passenger.new(kind, to, 100.0, 40.0)


func _seat_change(amount: float) -> StatModifier:
	return StatModifier.new(BusStats.Type.SEATS, StatModifier.Kind.FLAT, amount)


# Stats of a bus with an Airlock, so the player can kick.
func _airlock_stats() -> BusStats:
	var stats := BusStats.new()
	stats.get_traits().add(BusTraits.Type.AIRLOCK)
	return stats
