extends GdUnitTestSuite
## The credits screen's people: each a portrait of their own, dressed for what they did, and
## the playtesters under them.

const PREVIEW := "res://test/previews/creator_portraits_preview.tscn"
const SCREEN := "res://ui/credits/credits_screen.tscn"

var _window_size: Vector2i


func before() -> void:
	# Headless, the window is 64×64, and the canvas_items stretch would scale every
	# simulated click by 18. At the base size it scales by 1.
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1152, 648)


func after() -> void:
	get_tree().root.size = _window_size


func test_the_preview_shows_each_creator_as_their_own_alien_with_their_props() -> void:
	var runner := scene_runner(PREVIEW)
	await runner.simulate_frames(2)

	var portraits: Array[AlienPortrait] = []
	for node: Node in runner.scene().get_children():
		if node is AlienPortrait:
			portraits.append(node as AlienPortrait)
	assert_int(portraits.size()).is_equal(3)
	# Roni, Marko and Sami: a race each, so no two share a colour or a head.
	var skins: Array[Color] = []
	var heads: Array[PackedScene] = []
	for portrait: AlienPortrait in portraits:
		skins.append(portrait.skin_color)
		heads.append(portrait.head_model)
		# Glasses sit on two eyes.
		assert_int(portrait.eyes.size()).is_equal(2)
	(
		assert_array(skins)
		. is_equal(
			[
				Race.SKIN_COLORS[Race.Type.BLUE],
				Race.SKIN_COLORS[Race.Type.GREEN],
				Race.SKIN_COLORS[Race.Type.ORANGE],
			]
		)
	)
	assert_int(_distinct(heads)).is_equal(3)
	# What each wears and holds: glasses for Roni and Sami, and something of their trade.
	var glasses: Array[bool] = []
	for portrait: AlienPortrait in portraits:
		glasses.append(portrait.find_child("Glasses", true, false) != null)
	assert_array(glasses).is_equal([true, false, true])
	assert_object(portraits[0].find_child("Pencil", true, false)).is_not_null()
	assert_object(portraits[1].find_child("Laptop", true, false)).is_not_null()
	assert_object(portraits[2].find_child("Headphones", true, false)).is_not_null()


func test_playtesters_brings_every_playtester_in_and_team_sends_them_out() -> void:
	var runner := scene_runner(SCREEN)
	var button := runner.find_child("PlaytestersButton") as Button
	await runner.simulate_frames(5)
	assert_array(_shown_names(runner)).is_empty()

	await _click(runner, button)
	await runner.simulate_frames(120)
	var shown := _shown_names(runner)
	shown.sort()
	var names := PlaytesterGrid.NAMES.duplicate()
	names.sort()
	assert_array(shown).is_equal(names)
	assert_str(button.text).is_equal("Team")
	assert_array(_team_alphas(runner)).is_equal([0.0, 0.0, 0.0])

	await _click(runner, button)
	await runner.simulate_frames(120)
	assert_array(_shown_names(runner)).is_empty()
	assert_str(button.text).is_equal("Playtesters")
	assert_array(_team_alphas(runner)).is_equal([1.0, 1.0, 1.0])


func test_the_playtesters_rows_are_even() -> void:
	var runner := scene_runner(SCREEN)
	var grid := runner.find_child("Grid") as PlaytesterGrid
	var names: Array[String] = []
	for i: int in 16:
		names.append("Tester %d" % i)
	grid.show_names(names)
	var rows: Array[int] = []
	for row: Node in grid.get_children():
		if row is HBoxContainer:
			rows.append(row.get_child_count())
	assert_array(rows).is_equal([6, 5, 5])


# The names on the playtesters' cards that are in their places.
func _shown_names(runner: GdUnitSceneRunner) -> Array[String]:
	var names: Array[String] = []
	for row: Node in runner.find_child("Grid").get_children():
		for card: Node in row.get_children():
			if card is PlaytesterCard and (card as PlaytesterCard).away == 0.0:
				names.append((card as PlaytesterCard).playtester.display_name)
	return names


# How clearly each of the team's cards shows.
func _team_alphas(runner: GdUnitSceneRunner) -> Array[float]:
	var alphas: Array[float] = []
	for card: Control in runner.find_child("Cards").get_children():
		alphas.append(card.modulate.a)
	return alphas


func _click(runner: GdUnitSceneRunner, control: Control) -> void:
	runner.set_mouse_position(control.get_global_rect().get_center())
	runner.simulate_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()


func _distinct(heads: Array[PackedScene]) -> int:
	var seen: Dictionary[PackedScene, bool] = {}
	for head: PackedScene in heads:
		seen[head] = true
	return seen.size()
