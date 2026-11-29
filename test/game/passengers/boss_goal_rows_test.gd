extends GdUnitTestSuite
## Under The Boss's card, the player sees where The Boss still has them go: a row for each
## thing to fetch, struck through once met, until the way to the headquarters is given.

const PANEL := "res://game/passengers/passenger_panel.tscn"

var _planets: Array[Planet] = []


func before_test() -> void:
	_planets.clear()
	for at: Array in [["Brume", "Lyra"], ["Giant", "Vela"], ["Terminus", "Horizon"]]:
		var system: StarSystem = auto_free(StarSystem.new())
		system.display_name = at[1]
		var planet := Planet.new()
		planet.display_name = at[0]
		system.add_child(planet)
		add_child(system)
		_planets.append(planet)


func test_with_no_goals_there_are_no_rows_and_no_gap() -> void:
	var rows := _rows(_tracker())
	await await_idle_frame()

	assert_int(_row_list(rows).size()).is_equal(0)
	assert_int(rows.get_theme_constant(&"margin_top")).is_equal(0)


func test_each_thing_to_fetch_gets_a_row_with_its_planet_star_and_icon() -> void:
	var goals := _tracker()
	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	goals.add(FetchGoal.new(BossPickUp.BOWTIE, _planets[1]))
	var rows := _rows(goals)
	await await_idle_frame()

	var list := _row_list(rows)
	assert_int(list.size()).is_equal(2)
	assert_array(_texts(list[0])).contains_exactly(["Brume", "(Lyra)"])
	assert_array(_texts(list[1])).contains_exactly(["Giant", "(Vela)"])
	assert_object(_last_icon(list[0])).is_same(BossGoalRows.THING_ICONS[BossPickUp.BRIEFCASE])
	assert_object(_last_icon(list[1])).is_same(BossGoalRows.THING_ICONS[BossPickUp.BOWTIE])
	assert_int(rows.get_theme_constant(&"margin_top")).is_equal(TourStrip.GAP_ABOVE)


func test_answering_the_call_folds_the_rows_away_with_no_headquarters_row() -> void:
	var goals := _tracker()
	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	goals.add(FetchGoal.new(BossPickUp.BOWTIE, _planets[1]))
	for goal: Goal in goals.get_goals():
		goal.bus_docked((goal as FetchGoal).planet)
	var rows := _rows(goals)
	await await_millis(roundi(TourStrip.FADE_SECONDS * 1000.0) + 100)
	var shown := rows.get_combined_minimum_size().y
	assert_float(shown).is_greater(0.0)

	goals.add(StarGoal.new(HeadquartersTrip.GOAL_TEXT, _planets[2].star_system))
	# On the way out: fading, and still part of the way up.
	await await_millis(roundi(PassengerCard.FOLD_SECONDS * 500.0))
	assert_float(rows.modulate.a).is_less(1.0)
	assert_float(rows.get_combined_minimum_size().y).is_between(0.5, shown - 0.5)
	await await_millis(roundi(PassengerCard.FOLD_SECONDS * 1000.0) + 100)

	assert_int(_row_list(rows).size()).is_equal(0)
	assert_float(rows.get_combined_minimum_size().y).is_equal(0.0)
	# A goal changing later brings none back.
	goals.get_goals()[2].bus_docked(_planets[2])
	await await_idle_frame()
	assert_int(_row_list(rows).size()).is_equal(0)


func test_with_the_headquarters_already_given_there_are_no_rows() -> void:
	var goals := _tracker()
	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	goals.add(StarGoal.new(HeadquartersTrip.GOAL_TEXT, _planets[2].star_system))
	var rows := _rows(goals)
	await await_idle_frame()

	assert_int(_row_list(rows).size()).is_equal(0)
	assert_int(rows.get_theme_constant(&"margin_top")).is_equal(0)


func test_a_met_goal_stays_with_a_tick_in_its_planets_place() -> void:
	var goals := _tracker()
	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	var rows := _rows(goals)
	await await_idle_frame()
	assert_object(_row_list(rows)[0].get_child(0)).is_instanceof(PlanetIcon)

	goals.get_goals()[0].bus_docked(_planets[0])
	await await_idle_frame()

	var row := _row_list(rows)[0]
	var tick := row.get_child(0) as TextureRect
	assert_object(tick).is_not_null()
	assert_object(tick.texture).is_same(BossGoalRows.CHECK)
	assert_array(_texts(row)).contains_exactly(["Brume", "(Lyra)"])
	# The line through the names.
	assert_int((row.get_child(1) as Label).get_child_count()).is_equal(1)


func test_a_goal_added_later_gets_its_row_and_the_first_fades_them_in() -> void:
	var goals := _tracker()
	var rows := _rows(goals)
	await await_idle_frame()
	assert_float(rows.modulate.a).is_equal(1.0)

	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	assert_int(_row_list(rows).size()).is_equal(1)
	assert_float(rows.modulate.a).is_less(1.0)
	await await_millis(roundi(TourStrip.FADE_SECONDS * 1000.0) + 100)
	assert_float(rows.modulate.a).is_equal(1.0)

	goals.remove(goals.get_goals()[0])
	await await_idle_frame()
	assert_int(_row_list(rows).size()).is_equal(0)
	assert_int(rows.get_theme_constant(&"margin_top")).is_equal(0)


func test_on_the_panel_only_the_boss_has_the_rows_under_their_card() -> void:
	var runner := scene_runner(PANEL)
	var goals := _tracker()
	goals.add(FetchGoal.new(BossPickUp.BRIEFCASE, _planets[0]))
	runner.set_property("goals", goals)
	var cabin := Cabin.new()
	runner.scene().add_child(cabin)
	runner.set_property("cabin", cabin)
	await runner.simulate_frames(1)

	var boss := BossPassenger.create(_planets[0])
	BossPassenger.reveal(boss)
	cabin.board(boss)
	await runner.simulate_frames(2)

	var found := runner.scene().find_children("*", "BossGoalRows", true, false)
	assert_int(found.size()).is_equal(1)
	assert_int(_row_list(found[0] as BossGoalRows).size()).is_equal(1)


func _tracker() -> GoalTracker:
	var goals: GoalTracker = auto_free(GoalTracker.new())
	add_child(goals)
	return goals


func _rows(goals: GoalTracker) -> BossGoalRows:
	var rows: BossGoalRows = auto_free(BossGoalRows.new())
	rows.goals = goals
	add_child(rows)
	return rows


func _row_list(rows: BossGoalRows) -> Array[HBoxContainer]:
	var list: Array[HBoxContainer] = []
	var list_box := rows.get_child(0).get_child(0) as VBoxContainer
	for row: Node in list_box.get_children():
		if not row.is_queued_for_deletion():
			list.append(row as HBoxContainer)
	return list


func _texts(row: HBoxContainer) -> Array[String]:
	var texts: Array[String] = []
	for child: Node in row.get_children():
		if child is Label:
			texts.append((child as Label).text)
	return texts


func _last_icon(row: HBoxContainer) -> Texture2D:
	return (row.get_child(row.get_child_count() - 1) as TextureRect).texture
