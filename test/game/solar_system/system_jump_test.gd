extends GdUnitTestSuite
## The bus's jump to the next star system, when it overheats as it leaves. The jump takes
## the HUD away and hands the bus a route of its own to dock by ([Progression]), so the bus
## has to dock whatever its temperature was when the promotion came.

const SCENE := "res://game/solar_system/solar_system.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")


func before() -> void:
	SaveGame.use_test_files("system_jump")


func after() -> void:
	SaveGame.use_player_files()


# A jump that failed under the loading screen must not leave the next test paused.
func after_test() -> void:
	get_tree().paused = false
	await assert_func(SceneFlow, "is_busy").wait_until(5000).is_false()
	get_tree().root.set_disable_input(false)


# The player hit the sun as The Boss's promotion came: the bus overheated, and the jump takes
# less time than the cooldown, so it comes out of the jump still cooling. It once coasted to a
# stop in space with its route locked and the HUD still gone, for good: nothing docked it, so
# The Boss's arrival call never brought the HUD back.
func test_a_bus_that_overheated_as_the_promotion_came_still_docks_after_the_jump() -> void:
	SaveGame.mark_tutorial_done()
	SaveGame.write({})
	SaveGame.continue_saved()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	var jump := runner.find_child("SystemJump") as SystemJump
	jump.shows_loading_screen = false
	var lyra := runner.find_child("Lyra") as StarSystem
	var temperature := bus.temperature
	temperature.set_temperature(temperature.overheat_temperature)
	assert_bool(temperature.is_cooling()).is_true()
	monitor_signals(jump)

	(runner.find_child("Progression") as Progression).advance()

	await assert_signal(jump).wait_until(10000).is_emitted("finished", [lyra])
	(
		assert_bool(temperature.is_cooling())
		. override_failure_message(
			"The cooldown was over before the bus came out, which the test needs it not to be"
		)
		. is_true()
	)
	if is_failure():
		return
	var docked := await PauseProofWait.for_signal(bus.docked, 15000)
	assert_bool(docked).override_failure_message("The bus never docked after the jump").is_true()
