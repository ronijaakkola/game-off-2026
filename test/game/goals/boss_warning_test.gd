extends GdUnitTestSuite
## The Boss watching the player's work: in the red or under 2 stars for a few seconds, The
## Boss warns them; still so a minute later, they are fired, and the answers restart the
## level or leave for the main menu. Put right in time, The Boss is off their back.

const SCENE := "res://game/solar_system/solar_system.tscn"


func before() -> void:
	SaveGame.use_test_files("boss_warning")


func after() -> void:
	SaveGame.use_player_files()


func after_test() -> void:
	get_tree().paused = false


func test_in_the_red_the_boss_warns_and_then_fires_the_player() -> void:
	var runner := await _run()
	var warning := runner.find_child("BossWarning") as BossWarning
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel
	(runner.scene() as SolarSystem).get_ledger().credits = -50

	_play(warning, BossWarning.GRACE_SECONDS - 1.0)
	assert_bool(warning.is_calling()).is_false()
	_play(warning, 2.0)
	assert_bool(warning.is_calling()).is_true()
	_call_notice(runner).action_pressed.emit()
	assert_bool(panel.is_open()).is_true()
	panel.accept()
	await assert_func(panel, "is_open").wait_until(3000).is_false()
	assert_bool(warning.is_calling()).is_false()

	_play(warning, BossWarning.DEADLINE_SECONDS - 1.0)
	assert_bool(panel.is_open()).is_false()
	_play(warning, 2.0)
	assert_bool(panel.is_open()).is_true()
	var restart := panel.find_child("AcceptButton", true, false) as Button
	var main_menu := panel.find_child("DeclineButton", true, false) as Button
	await assert_func(restart, "get_text").wait_until(3000).is_equal(BossWarning.RESTART_ANSWER)
	assert_str(main_menu.text).is_equal(BossWarning.MAIN_MENU_ANSWER)
	var reason := panel.find_child("QuestLabel", true, false) as Label
	assert_str(reason.text).is_equal("You were fired for going bankrupt (-50 $).")


func test_put_right_in_time_the_boss_is_off_the_players_back() -> void:
	var runner := await _run()
	var warning := runner.find_child("BossWarning") as BossWarning
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel
	var notices := runner.find_child("Notices") as NoticeStack
	var ledger := (runner.scene() as SolarSystem).get_ledger()
	ledger.credits = -50
	_play(warning, BossWarning.GRACE_SECONDS + 1.0)
	_call_notice(runner).action_pressed.emit()
	panel.accept()
	await assert_func(panel, "is_open").wait_until(3000).is_false()

	ledger.credits = 20
	await runner.simulate_frames(2)
	var texts := notices.get_notices().map(func(notice: Notice) -> String: return notice.get_text())
	assert_array(texts).contains([BossWarning.RECOVERED])
	_play(warning, BossWarning.DEADLINE_SECONDS + 1.0)
	assert_bool(panel.is_open()).is_false()
	assert_bool(warning.is_calling()).is_false()


func test_put_right_while_the_warning_rings_the_call_goes() -> void:
	var runner := await _run()
	var warning := runner.find_child("BossWarning") as BossWarning
	var panel := runner.find_child("TransmissionPanel") as TransmissionPanel
	var ledger := (runner.scene() as SolarSystem).get_ledger()
	ledger.credits = -50
	_play(warning, BossWarning.GRACE_SECONDS + 1.0)
	var notice := _call_notice(runner)
	assert_bool(warning.is_calling()).is_true()

	ledger.credits = 20
	_play(warning, 1.0)
	assert_bool(warning.is_calling()).is_false()
	_play(warning, BossWarning.ANSWER_SECONDS)
	notice.action_pressed.emit()
	assert_bool(panel.is_open()).is_false()


func test_a_few_bad_first_rides_get_no_call() -> void:
	var runner := await _run()
	var warning := runner.find_child("BossWarning") as BossWarning
	var ledger := (runner.scene() as SolarSystem).get_ledger()
	for i: int in BossWarning.RATED_RIDES - 1:
		ledger.rate(1.0)
	_play(warning, BossWarning.GRACE_SECONDS + 1.0)
	assert_bool(warning.is_calling()).is_false()
	ledger.rate(1.0)
	_play(warning, BossWarning.GRACE_SECONDS + 1.0)
	assert_bool(warning.is_calling()).is_true()


# [param seconds] of play pass for [param warning] in a few steps, as frames would: a scene
# test can't wait out a minute.
func _play(warning: BossWarning, seconds: float) -> void:
	var steps := 4
	for step: int in steps:
		warning._process(seconds / steps)


# A continued run, so no first-shift call rings over the warnings.
func _run() -> GdUnitSceneRunner:
	SaveGame.mark_tutorial_done()
	SaveGame.write({})
	SaveGame.continue_saved()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	return runner


func _call_notice(runner: GdUnitSceneRunner) -> Notice:
	var notices := runner.find_child("Notices") as NoticeStack
	for notice: Notice in notices.get_notices():
		if notice.get_text() == NoticeStack.CALL_TEXT:
			return notice
	return null
