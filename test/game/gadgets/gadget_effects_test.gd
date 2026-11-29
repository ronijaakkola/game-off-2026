extends GdUnitTestSuite
## What Tim's Gadgets do in the game, and that Major Tim pays each only once.

const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")
const SCENE := "res://game/solar_system/solar_system.tscn"


func test_the_homing_beacon_has_more_capsules_drift_and_sooner() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var field := runner.find_child("CapsuleField") as CapsuleField
	var most := field.max_capsules[0]
	var wait := field.min_interval

	(runner.find_child("TimGadgets") as TimGadgets).give(Gadget.make(Gadget.BEACON))

	assert_int(field.max_capsules[0]).is_equal(most + GadgetEffects.BEACON_EXTRA)
	assert_float(field.min_interval).is_equal_approx(wait * GadgetEffects.BEACON_WAIT, 0.001)


func test_the_vacuum_draws_a_capsule_in_and_the_slipstream_bursts_as_it_is_collected() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var field := runner.find_child("CapsuleField") as CapsuleField
	field.enabled = false
	var bus := runner.find_child("Bus") as FrameshiftBus
	var gadgets := runner.find_child("TimGadgets") as TimGadgets
	var effects := runner.find_child("GadgetEffects") as GadgetEffects
	var speed := bus.get_stats().get_stat(BusStats.Type.MAX_SPEED)
	var top := speed.get_value()
	gadgets.give(Gadget.make(Gadget.VACUUM))
	gadgets.give(Gadget.make(Gadget.SLIPSTREAM))

	# Out of the bus's own reach, inside the vacuum's.
	var capsule := field.spawn(
		bus.global_position + Vector3(1.2, 0.0, 0.0), Capsule.Contents.CREDITS
	)
	capsule.velocity = Vector3.ZERO
	await PauseProofWait.for_condition(func() -> bool: return field.get_capsules().is_empty(), 5000)

	assert_array(field.get_capsules()).is_empty()
	assert_bool(effects.is_bursting()).is_true()
	assert_float(speed.get_value()).is_equal_approx(top * 1.5, 0.001)

	await PauseProofWait.for_condition(func() -> bool: return not effects.is_bursting(), 5000)

	assert_bool(effects.is_bursting()).is_false()
	assert_float(speed.get_value()).is_equal_approx(top, 0.001)


func test_major_tim_pays_credits_where_the_player_has_the_gadget() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(3)
	var gadgets := runner.find_child("TimGadgets") as TimGadgets
	var quest := HopQuest.new()
	quest.pick_reward()
	assert_str(quest.reward_gadget.id).is_equal(Gadget.BEACON)
	assert_int(quest.reward_credits).is_equal(0)

	gadgets.give(quest.reward_gadget)
	gadgets.give(Gadget.make(Gadget.BEACON))
	var again := HopQuest.new()
	again.gadget_held = gadgets.has_for_level(0)
	again.pick_reward()

	assert_int(gadgets.get_gadgets().size()).is_equal(1)
	assert_object(again.reward_gadget).is_null()
	assert_int(again.reward_credits).is_equal(HopQuest.HOP_REWARD_CREDITS[0])


func test_the_gadgets_come_back_from_a_save() -> void:
	var gadgets := auto_free(TimGadgets.new()) as TimGadgets
	add_child(gadgets)
	gadgets.give(Gadget.make(Gadget.VACUUM))
	gadgets.give(Gadget.make(Gadget.BEACON))
	var back := auto_free(TimGadgets.new()) as TimGadgets
	add_child(back)

	back.load_save(gadgets.to_save())

	assert_bool(back.has(Gadget.VACUUM)).is_true()
	assert_str(back.get_gadgets()[0].id).is_equal(Gadget.VACUUM)
	assert_int(back.get_gadgets().size()).is_equal(2)


func after_test() -> void:
	get_tree().paused = false
