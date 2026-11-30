extends GdUnitTestSuite
## How likely a capsule is to hold the castaway, through CapsuleField's public calls, and in
## the game, that the castaway boards only once the player accepts their quest, turns up
## while a passenger's quest is under way and runs alongside it, that the first call to
## ring fills the star system with capsules, and in the first star system hops out, paying
## only the reward, where the bus comes to rest.

const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")
const PREVIEW := "res://test/previews/capsules_preview.tscn"


func test_the_castaway_waits_for_a_miss_then_gets_likelier_until_certain() -> void:
	var field := auto_free(CapsuleField.new()) as CapsuleField
	field.passenger_chance = 0.1
	field.pity_step = 0.15
	add_child(field)
	field.start(null, 1)

	assert_float(field.get_castaway_chance()).is_equal(0.0)
	field.castaway_misses = 1
	assert_float(field.get_castaway_chance()).is_equal_approx(0.25, 0.001)
	field.castaway_misses = 3
	assert_float(field.get_castaway_chance()).is_equal_approx(0.55, 0.001)
	field.castaway_misses = 6
	assert_float(field.get_castaway_chance()).is_equal(1.0)
	field.castaway_misses = 20
	assert_float(field.get_castaway_chance()).is_equal(1.0)


func test_the_castaway_is_certain_in_the_first_star_system_after_a_miss() -> void:
	var field := auto_free(CapsuleField.new()) as CapsuleField
	field.passenger_chance = 0.1
	field.first_system_chance = 1.0
	add_child(field)

	field.start(null, 0)
	assert_float(field.get_castaway_chance()).is_equal(0.0)
	field.castaway_misses = 1
	assert_float(field.get_castaway_chance()).is_equal(1.0)
	field.start(null, 1)
	assert_float(field.get_castaway_chance()).is_equal_approx(0.25, 0.001)


func test_the_castaway_boards_only_once_their_quest_is_accepted() -> void:
	var runner := scene_runner(PREVIEW)
	var cabin := await _collect_castaway_capsule(runner)
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel

	assert_bool(panel.is_open()).is_true()
	assert_array(cabin.get_passengers()).is_empty()

	panel.accept()
	await PauseProofWait.for_condition(func() -> bool: return not get_tree().paused, 5000)
	await runner.simulate_frames(2)

	assert_int(cabin.get_passengers().size()).is_equal(1)
	assert_bool(Castaway.is_castaway(cabin.get_passengers()[0])).is_true()
	var giver := runner.find_child("QuestGiver") as QuestGiver
	assert_object(giver.get_castaway_quest()).is_not_null()


func test_a_declined_castaway_stays_adrift_and_is_found_for_the_system() -> void:
	var runner := scene_runner(PREVIEW)
	var cabin := await _collect_castaway_capsule(runner)
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel

	panel.close()
	await PauseProofWait.for_condition(func() -> bool: return not get_tree().paused, 5000)
	await runner.simulate_frames(2)

	assert_array(cabin.get_passengers()).is_empty()
	var giver := runner.find_child("QuestGiver") as QuestGiver
	assert_object(giver.get_castaway_quest()).is_null()
	assert_bool((runner.find_child("CapsuleField") as CapsuleField).castaway_found).is_true()


func test_the_castaway_turns_up_and_rides_alongside_a_passengers_quest() -> void:
	var runner := scene_runner(PREVIEW)
	await runner.simulate_frames(3)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var cabin := runner.find_child("Cabin") as Cabin
	var giver := runner.find_child("QuestGiver") as QuestGiver
	var waiting := runner.find_child("WaitingPassengers") as WaitingPassengers
	var commuter := waiting.create(bus.get_docked_planet())
	cabin.board(commuter)
	var errand := ErrandQuest.new()
	errand.passenger = commuter
	errand.planet = commuter.destination
	errand.accept()
	giver.take_on(errand)
	assert_bool(giver.can_rescue()).is_true()

	await _collect_castaway_capsule(runner)
	(runner.find_child("TransmissionPanel") as TransmissionPanel).accept()
	await PauseProofWait.for_condition(func() -> bool: return not get_tree().paused, 5000)
	await runner.simulate_frames(2)

	assert_object(giver.get_quest()).is_same(errand)
	assert_object(giver.get_castaway_quest()).is_instanceof(HopQuest)
	assert_array(giver.get_quests()).contains([errand, giver.get_castaway_quest()])
	assert_bool(giver.can_rescue()).is_false()


func test_the_first_call_to_ring_fills_the_star_system_before_it_is_answered() -> void:
	var runner := scene_runner("res://game/solar_system/solar_system.tscn")
	await runner.simulate_frames(3)
	var field := runner.find_child("CapsuleField") as CapsuleField
	var giver := runner.find_child("QuestGiver") as QuestGiver
	field.start(field.ledger, 0)
	var before := field.get_capsules().size()

	giver.call_rang.emit()

	assert_int(field.get_capsules().size()).is_greater(before)
	assert_bool(field.call_answered).is_false()


func test_in_the_first_star_system_the_castaway_hops_out_where_the_bus_comes_to_rest() -> void:
	var runner := scene_runner(PREVIEW)
	var cabin := await _collect_castaway_capsule(runner)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var giver := runner.find_child("QuestGiver") as QuestGiver
	var ledger := (runner.find_child("SolarSystem") as SolarSystem).get_ledger()
	(runner.find_child("TransmissionPanel") as TransmissionPanel).accept()
	await PauseProofWait.for_condition(func() -> bool: return not get_tree().paused, 5000)
	await runner.simulate_frames(2)
	var quest := giver.get_castaway_quest() as HopQuest
	assert_object(quest).is_not_null()
	if is_failure():
		return
	var goal := quest.goal as HopGoal
	# Across the star is a long flight: the hop location moves to just off the bus.
	goal.spot = bus.global_position + Vector3(-1.5, 0.0, 1.5)
	var credits := ledger.credits
	var rated := ledger.get_rating_count()

	bus.plot_course(RouteStop.at_point(goal.spot))
	bus.frameshift_held = true
	await PauseProofWait.for_condition(func() -> bool: return not goal.is_active(), 8000)
	await runner.simulate_frames(2)

	assert_int(goal.state).is_equal(Goal.State.COMPLETED)
	assert_array(cabin.get_passengers()).is_empty()
	assert_int(ledger.credits).is_equal(credits)
	var gadgets := runner.find_child("TimGadgets") as TimGadgets
	assert_bool(gadgets.has(Gadget.BEACON)).is_true()
	# The gadget is the player's at once, and turns up on the bus a little later.
	var row := runner.find_child("GadgetRow") as GadgetRow
	assert_array(row.get_heads()).is_empty()
	await PauseProofWait.for_condition(func() -> bool: return not row.get_heads().is_empty(), 6000)
	assert_int(row.get_heads().size()).is_equal(1)
	assert_int(ledger.get_rating_count()).is_equal(rated)


func test_a_capsule_pays_and_adds_fuel_and_the_reserve_tank_fills_it() -> void:
	var runner := scene_runner(PREVIEW)
	await runner.simulate_frames(3)
	var field := runner.find_child("CapsuleField") as CapsuleField
	var bus := runner.find_child("Bus") as FrameshiftBus
	var quick := runner.find_child("BusQuickText") as BusQuickText
	var ledger := (runner.find_child("SolarSystem") as SolarSystem).get_ledger()
	var tank := bus.get_fuel_tank()
	tank.fuel = tank.capacity * 0.5
	var credits := ledger.credits

	field.spawn(bus.global_position, Capsule.Contents.CREDITS)
	await runner.simulate_frames(2)
	assert_int(ledger.credits).is_greater(credits)
	assert_float(tank.get_fraction()).is_equal_approx(0.5 + field.fuel_gain, 0.001)
	(
		assert_array(Array(quick.get_texts()))
		. is_equal(
			[
				"+%d" % (ledger.credits - credits),
				CapsuleField.FUEL_GAIN_TEXT % roundi(field.fuel_gain * 100.0),
			]
		)
	)

	tank.fuel = tank.capacity * 0.5
	bus.get_stats().get_traits().add(BusTraits.Type.RESERVE_TANK)
	credits = ledger.credits
	field.spawn(bus.global_position, Capsule.Contents.CREDITS)
	await runner.simulate_frames(2)
	assert_int(ledger.credits).is_greater(credits)
	assert_float(tank.get_fraction()).is_equal(1.0)
	# Both show over the bus, the reward on top.
	assert_array(Array(quick.get_texts())).is_equal(
		["+%d" % (ledger.credits - credits), CapsuleField.FULL_TANK_TEXT]
	)


func after_test() -> void:
	get_tree().paused = false


# Puts the castaway's capsule on the bus and waits until their transmission has opened.
func _collect_castaway_capsule(runner: GdUnitSceneRunner) -> Cabin:
	await runner.simulate_frames(3)
	var field := runner.find_child("CapsuleField") as CapsuleField
	var bus := runner.find_child("Bus") as FrameshiftBus
	field.spawn(bus.global_position, Capsule.Contents.PASSENGER)
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel
	await PauseProofWait.for_condition(panel.is_open, 8000)
	return runner.find_child("Cabin") as Cabin
