extends GdUnitTestSuite
## The last choice: it opens paused with both callers on the line, and each answer plays
## its ending. Kicking throws The Boss out, and the hole takes them; fleeing jumps the bus
## out for good. The choice ends the run the main menu started, and a scene run on its own
## leaves the save alone.

const HORIZON := "res://test/previews/horizon_preview.tscn"
const PauseProofWait := preload("res://test/support/pause_proof_wait.gd")


func before() -> void:
	SaveGame.use_test_files("headquarters_ending")


func after() -> void:
	SaveGame.use_player_files()


func before_test() -> void:
	SaveGame.delete()
	# The endings change to the end screen, which would take the test's scene with it: a
	# scene change already under way ignores that call.
	SceneFlow._busy = true


func after_test() -> void:
	SceneFlow._busy = false
	get_tree().paused = false


func test_the_choice_pauses_the_game_with_both_callers_on_the_line() -> void:
	var runner := scene_runner(HORIZON)
	var panel := await _ask(runner)

	assert_bool(get_tree().paused).is_true()
	assert_str((panel.find_child("FirstName") as Label).text).is_equal("The CEO")
	assert_str((panel.find_child("SecondName") as Label).text).is_equal("Your Boss")
	assert_str((panel.find_child("FirstLabel") as Label).text).is_equal("Kick the boss out")
	assert_str((panel.find_child("SecondLabel") as Label).text).is_equal("Frameshift away")
	# A click alone chooses nothing: the buttons are held.
	(panel.find_child("FirstButton") as HoldButton).pressed.emit()
	await runner.simulate_frames(10)
	assert_bool(panel.is_open()).is_true()


func test_kicking_throws_the_boss_out_and_the_hole_takes_them() -> void:
	_continue_at_terminus()
	var runner := scene_runner(HORIZON)
	var panel := await _ask(runner)
	var ending := runner.find_child("HeadquartersEnding") as HeadquartersEnding
	var hole := (runner.find_child("StarMap") as StarMap).headquarters

	panel.choose(true)

	var thrown := func() -> bool: return is_instance_valid(ending._figure)
	assert_bool(await PauseProofWait.for_condition(thrown, 10000)).is_true()
	assert_bool(get_tree().paused).is_false()
	assert_int(Campaign.get_ending()).is_equal(Campaign.Ending.KILLED)
	var from := ending._figure.global_position.distance_to(hole.global_position)
	await runner.simulate_frames(120)
	if is_instance_valid(ending._figure):
		var now := ending._figure.global_position.distance_to(hole.global_position)
		assert_float(now).is_less(from)
	var gone := func() -> bool: return not is_instance_valid(ending._figure)
	assert_bool(await PauseProofWait.for_condition(gone, 20000)).is_true()


func test_fleeing_jumps_the_bus_out_for_good() -> void:
	_continue_at_terminus()
	var runner := scene_runner(HORIZON)
	var panel := await _ask(runner)
	var jump := runner.find_child("SystemJump") as SystemJump

	panel.choose(false)

	assert_bool(await PauseProofWait.for_signal(jump.left, 20000)).is_true()
	assert_bool(jump.is_jumping()).is_true()
	assert_int(Campaign.get_ending()).is_equal(Campaign.Ending.SAVED)


func test_a_scene_run_on_its_own_leaves_the_save_alone() -> void:
	var runner := scene_runner(HORIZON)
	var panel := await _ask(runner)
	var jump := runner.find_child("SystemJump") as SystemJump

	panel.choose(false)

	assert_bool(await PauseProofWait.for_signal(jump.left, 20000)).is_true()
	assert_bool(SaveGame.has_save()).is_false()
	assert_int(Campaign.get_ending()).is_equal(Campaign.Ending.NONE)


# The run continues docked at Terminus, as the main menu's Continue would have it.
func _continue_at_terminus() -> void:
	SaveGame.start_run({"bus_planet": "Terminus"})


# Opens the choice, as the CEO's call closing does.
func _ask(runner: GdUnitSceneRunner) -> ChoicePanel:
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	(runner.find_child("HeadquartersEnding") as HeadquartersEnding).ask()
	var panel := runner.find_child("ChoicePanel") as ChoicePanel
	assert_bool(await PauseProofWait.for_condition(panel.is_open, 4000)).is_true()
	return panel
