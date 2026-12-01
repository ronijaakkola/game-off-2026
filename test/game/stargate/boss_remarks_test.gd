extends GdUnitTestSuite
## What The Boss says from their seat: a once-only line as their briefcase is fetched, which
## a save keeps as said, and a new line clearing the one showing, so two never show.

const SOL := "res://test/previews/sol_preview.tscn"


func after_test() -> void:
	get_tree().paused = false


func test_the_boss_says_a_line_once_as_their_briefcase_is_fetched() -> void:
	var runner := await _with_boss_on_board()
	var pick_up := runner.find_child("BossPickUp") as BossPickUp
	var bus := runner.find_child("Bus") as FrameshiftBus
	var remarks := runner.find_child("BossRemarks") as BossRemarks

	bus.docked.emit(pick_up.briefcase_planet)
	await runner.simulate_frames(5, 20)

	assert_array(_showing(runner)).is_equal([_plain(BossRemarks.BRIEFCASE_LINE)])
	var said: Array = remarks.to_save()["said"]
	assert_array(said).contains([BossRemarks.BRIEFCASE_LINE])


func test_a_new_line_clears_the_one_showing() -> void:
	var runner := await _with_boss_on_board()
	var bus := runner.find_child("Bus") as FrameshiftBus
	var horn := runner.find_child("BusHorn") as BusHorn
	for i: int in BossRemarks.HONKS:
		horn.honked.emit()
	await runner.simulate_frames(5, 20)
	assert_array(_showing(runner)).is_equal([_plain(BossRemarks.HONK_LINE)])

	bus.tow_to(runner.find_child("Mars") as Planet)
	await runner.simulate_frames(5, 20)

	assert_array(_showing(runner)).is_equal([_plain(BossRemarks.TOW_LINE)])


# Sol with the stargate built and The Boss on board, the player with the bus.
func _with_boss_on_board() -> GdUnitSceneRunner:
	var runner := scene_runner(SOL)
	await runner.simulate_frames(2)
	(runner.find_child("FirstShiftCall") as FirstShiftCall).cancel()
	var boss := BossPassenger.create(runner.find_child("Earth") as Planet)
	BossPassenger.reveal(boss)
	(runner.find_child("Cabin") as Cabin).board(boss)
	(runner.find_child("BossPickUp") as BossPickUp).load_save({"stage": BossPickUp.Stage.BUILT})
	await runner.simulate_frames(2)
	return runner


# What the notices that aren't leaving say, top first.
func _showing(runner: GdUnitSceneRunner) -> Array[String]:
	var texts: Array[String] = []
	for notice: Notice in (runner.find_child("Notices") as NoticeStack).get_notices():
		if not notice.is_leaving():
			texts.append(notice.get_text())
	return texts


# [param line] without its text tags, as a notice gives it back.
func _plain(line: String) -> String:
	return RegEx.create_from_string("\\[[^\\]]*\\]").sub(line, "", true)
