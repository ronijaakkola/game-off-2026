extends GdUnitTestSuite

const SCENE := "res://core/scene_flow/loading_card.tscn"
const LEVEL_1 := "res://shared/level_art/level_1.tres"


func before() -> void:
	SaveGame.use_test_files("loading_card")


func after() -> void:
	SaveGame.delete()
	SaveGame.use_player_files()


func before_test() -> void:
	SaveGame.delete()


# Killed part way, the drop left the button high, and the next drop started from there.
func test_a_level_shown_while_start_drops_in_leaves_the_button_where_it_rests() -> void:
	var runner := scene_runner(SCENE)
	var card := runner.scene() as LoadingCard
	var start := runner.find_child("StartButton") as Button
	var level := load(LEVEL_1) as Level
	card.show_level(level)
	card.show_start()
	await runner.simulate_frames(2)
	var rest := start.position.y
	card.show_level(level)
	card.wait_for_start()
	await runner.simulate_frames(2)
	assert_float(start.position.y).override_failure_message("Not dropping").is_less(rest)

	card.show_level(level)

	assert_float(start.position.y).is_equal(rest)
	assert_float(start.modulate.a).is_equal(1.0)


func test_a_level_shows_its_first_tip_the_first_time() -> void:
	var runner := scene_runner(SCENE)
	var card := runner.scene() as LoadingCard
	var level := load(LEVEL_1) as Level

	card.show_level(level)

	assert_str((runner.find_child("TipBody") as Label).text).is_equal(level.first_tip)


# Fired in Level 1, or leaving before its first save, the player has no run and hasn't
# finished the level, and saw the first tip again on every try.
func test_a_level_shows_its_first_tip_only_once_with_no_run_saved() -> void:
	var runner := scene_runner(SCENE)
	var card := runner.scene() as LoadingCard
	var level := load(LEVEL_1) as Level
	card.show_level(level)
	Campaign.forfeit(level)

	card.show_level(level)

	assert_str((runner.find_child("TipBody") as Label).text).is_not_equal(level.first_tip)


# The tip about queueing stops leaves the key's name to the game.
func test_no_tip_shows_a_name_left_unfilled() -> void:
	var runner := scene_runner(SCENE)
	var card := runner.scene() as LoadingCard
	var tip := runner.find_child("TipBody") as Label
	var seen: Dictionary[String, bool] = {}

	for level: Level in Campaign.LEVELS:
		for i: int in 200:
			card.show_level(level)
			seen[tip.text] = true

	(
		assert_bool(
			"Hold Shift while setting a route to queue several stops in a row. Smart!" in seen
		)
		. is_true()
	)
	for text: String in seen:
		assert_str(text).not_contains("{")
