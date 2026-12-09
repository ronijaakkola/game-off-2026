extends GdUnitTestSuite
## Continuing a saved run puts its research back: the upgrades, whether the save keys them
## by their tree or, from before trees left their planets, by the planet their tree was
## at, and in any of the trees' layouts, and the research stages that were
## open. A New game after the tutorial starts at Terra. The first save in another star
## system keeps the run as that level began, and starting the level from it starts there.
## Going back to an earlier star through the stargate leaves the run in the furthest level.
## Once the last choice has ended the run, nothing saves over it.

const SCENE := "res://game/solar_system/solar_system.tscn"


func before() -> void:
	SaveGame.use_test_files("game_saver")


func after() -> void:
	SaveGame.use_player_files()


func test_continuing_puts_back_the_research_and_its_open_stages() -> void:
	# Speed I by its tree where the first layout had it, and Door chime by Terra, where the
	# green tree used to be.
	SaveGame.write({"research": ["blue_tree/0/0", "Terra/0/1"], "research_stages": 2})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	assert_str(_upgrade_at(lab, "Performance", 0, 2).title).is_equal("Speed I")
	assert_bool(research.is_researched(_upgrade_at(lab, "Performance", 0, 2))).is_true()
	assert_bool(research.is_researched(_upgrade_at(lab, "Planets", 0, 1))).is_true()
	assert_bool(research.is_researched(_upgrade_at(lab, "Comfort", 0, 0))).is_false()
	assert_int(research.get_open_stages()).is_equal(2)


func test_a_save_in_the_layout_now_keys_upgrades_where_they_sit() -> void:
	SaveGame.write({"research": ["orange_tree/0/0"], "research_layout": ResearchLayouts.CURRENT})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	assert_str(_upgrade_at(lab, "Comfort", 0, 0).title).is_equal("Pillows")
	assert_bool(lab.get_research().is_researched(_upgrade_at(lab, "Comfort", 0, 0))).is_true()


func test_a_save_in_the_second_layout_finds_the_upgrades_that_moved_trees() -> void:
	# Slingshot, Relocation permit and Express service where the second layout had them.
	var keys := ["blue_tree/4/3", "blue_tree/5/2", "green_tree/4/4"]
	SaveGame.write({"research": keys, "research_layout": 2})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	var moved: Array[Upgrade] = [
		_upgrade_at(lab, "Performance", 5, 2),
		_upgrade_at(lab, "Planets", 5, 2),
		_upgrade_at(lab, "Comfort", 4, 0),
	]
	var titles: Array[String] = []
	for upgrade: Upgrade in moved:
		titles.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_true()
	assert_array(titles).is_equal(["Slingshot", "Relocation permit", "Express service"])


func test_a_save_in_the_third_layout_moves_slingshot_and_drops_asteroid_shielding() -> void:
	# Asteroid shielding and Slingshot where the third layout had them.
	SaveGame.write({"research": ["blue_tree/4/1", "blue_tree/5/2"], "research_layout": 3})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	var slingshot := _upgrade_at(lab, "Performance", 5, 2)
	var surfing := _upgrade_at(lab, "Performance", 4, 0)
	assert_str(slingshot.title).is_equal("Slingshot")
	assert_bool(research.is_researched(slingshot)).is_true()
	assert_str(surfing.title).is_equal("Asteroid surfing")
	assert_bool(research.is_researched(surfing)).is_false()


func test_a_save_in_the_fifth_layout_swaps_the_performance_tree_s_moved_upgrades() -> void:
	# Efficient burn and Slingshot where the fifth layout had them.
	SaveGame.write({"research": ["blue_tree/3/1", "blue_tree/4/0"], "research_layout": 5})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	var researched: Array[String] = []
	var left: Array[String] = []
	for place: Vector2i in [Vector2i(3, 4), Vector2i(5, 2)]:
		var upgrade := _upgrade_at(lab, "Performance", place.x, place.y)
		researched.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_true()
	for place: Vector2i in [Vector2i(3, 1), Vector2i(4, 0)]:
		var upgrade := _upgrade_at(lab, "Performance", place.x, place.y)
		left.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_false()
	assert_array(researched).is_equal(["Efficient burn", "Slingshot"])
	assert_array(left).is_equal(["Reserve tank", "Asteroid surfing"])


func test_a_save_in_the_sixth_layout_finds_the_upgrades_that_moved() -> void:
	# Honk, the Remote terminal and the Snack cart where the sixth layout had them.
	var keys := ["green_tree/2/0", "green_tree/4/2", "orange_tree/1/3"]
	SaveGame.write({"research": keys, "research_layout": 6})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	var researched: Array[String] = []
	var left: Array[String] = []
	var moved: Array[Upgrade] = [
		_upgrade_at(lab, "Planets", 3, 0),
		_upgrade_at(lab, "Planets", 4, 4),
		_upgrade_at(lab, "Comfort", 1, 4),
	]
	for upgrade: Upgrade in moved:
		researched.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_true()
	for upgrade: Upgrade in [_upgrade_at(lab, "Planets", 2, 0), _upgrade_at(lab, "Planets", 4, 2)]:
		left.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_false()
	assert_array(researched).is_equal(["Honk", "Remote terminal", "Snack cart"])
	assert_array(left).is_equal(["Passenger happiness survey", "Loyalty program"])


func test_a_save_in_the_fourth_layout_moves_the_comfort_tree_s_left_edge() -> void:
	# Sleeping pods, the Airlock, Karaoke and the Express service where the fourth layout
	# had them.
	var keys := ["orange_tree/3/0", "orange_tree/3/1", "orange_tree/4/0", "orange_tree/4/1"]
	SaveGame.write({"research": keys, "research_layout": 4})
	SaveGame.continue_saved()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var lab := runner.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	var titles: Array[String] = []
	for place: Vector2i in [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]:
		var upgrade := _upgrade_at(lab, "Comfort", place.x, place.y)
		titles.append(upgrade.title)
		assert_bool(research.is_researched(upgrade)).is_true()
	assert_array(titles).is_equal(["Sleeping pods", "Airlock", "Express service"])


func test_a_new_game_after_the_tutorial_starts_docked_at_terra() -> void:
	SaveGame.mark_tutorial_done()
	SaveGame.start_new()

	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)

	var bus := runner.find_child("Bus") as FrameshiftBus
	assert_bool((runner.find_child("MapZoom") as MapZoom).is_zoomed()).is_false()
	assert_object(bus.get_docked_planet()).is_same(runner.find_child("Terra"))


func _upgrade_at(lab: ResearchLab, tree_title: String, tier: int, column: int) -> Upgrade:
	for tree: ResearchTree in lab.trees:
		if tree.title != tree_title:
			continue
		for upgrade: Upgrade in tree.upgrades:
			if upgrade.tier == tier and upgrade.column == column:
				return upgrade
	return null


func test_the_first_save_in_a_new_system_keeps_the_run_as_its_level_began() -> void:
	SaveGame.delete()
	SaveGame.write({SavedStarMap.KEY: SavedStarMap.make(2, false, "Vela")})
	SaveGame.continue_saved()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var saver := runner.find_child("GameSaver") as GameSaver
	var star_map := runner.find_child("StarMap") as StarMap
	saver._write()
	assert_dict(_kept_starts()).is_empty()

	star_map.enter(runner.find_child("Lyra") as StarSystem)
	saver._write()
	assert_dict(_kept_starts()).contains_keys(["2"])
	assert_int(int(SaveGame.read_campaign()["done"])).is_equal(1)
	var kept: Dictionary = _kept_starts()["2"]
	# Later saves in the same system leave the start as it was.
	SaveGame.write_campaign({"done": 1, "starts": {"2": {"marker": true}}})
	saver._write()
	assert_bool(bool((_kept_starts()["2"] as Dictionary).get("marker", false))).is_true()
	assert_str(SavedStarMap.get_system(SavedStarMap.of(kept))).is_equal("Lyra")


func test_a_save_after_going_back_through_the_stargate_keeps_the_furthest_level() -> void:
	SaveGame.delete()
	SaveGame.write({SavedStarMap.KEY: SavedStarMap.make(3, false, "Sol", 3)})
	SaveGame.continue_saved()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var star_map := runner.find_child("StarMap") as StarMap

	star_map.enter(runner.find_child("Lyra") as StarSystem)
	(runner.find_child("GameSaver") as GameSaver)._write()

	var saved := SavedStarMap.of(SaveGame.get_saved_run())
	assert_str(SavedStarMap.get_system(saved)).is_equal("Sol")
	assert_dict(_kept_starts()).is_empty()


# A save from before saves kept their system says nothing of where its run was.
func test_continuing_a_save_without_its_system_keeps_no_start() -> void:
	SaveGame.delete()
	SaveGame.write({SavedStarMap.KEY: SavedStarMap.make(2, false, ""), "bus_planet": "Hither"})
	SaveGame.continue_saved()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	(runner.find_child("GameSaver") as GameSaver)._write()
	assert_dict(_kept_starts()).is_empty()


func test_starting_level_2_from_its_kept_start_docks_in_lyra() -> void:
	SaveGame.delete()
	var start := {SavedStarMap.KEY: SavedStarMap.make(2, false, "Lyra")}
	start["bus_planet"] = "Hither"
	SaveGame.write_campaign({"done": 1, "starts": {"2": start}})
	SaveGame.write({SavedStarMap.KEY: SavedStarMap.make(1, false, "Vela")})
	Campaign._start(load("res://shared/level_art/level_2.tres"), false)
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var bus := runner.find_child("Bus") as FrameshiftBus
	assert_str(String(bus.get_docked_planet().name)).is_equal("Hither")
	var star_map := runner.find_child("StarMap") as StarMap
	assert_str(String(star_map.get_current().name)).is_equal("Lyra")


# A tow or a jump after the last choice docks the bus, and a save then would bring the
# finished run back as one to continue.
func test_nothing_saves_over_the_run_the_last_choice_ended() -> void:
	SaveGame.delete()
	SaveGame.start_new()
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var saver := runner.find_child("GameSaver") as GameSaver

	saver.finish_campaign(Campaign.Ending.SAVED)
	saver.save_at(runner.find_child("Terra") as Planet)

	assert_bool(SaveGame.get_saved_run().get(Campaign.FINISHED_KEY, false)).is_true()
	assert_bool(saver.is_saved_run()).is_false()
	assert_int(Campaign.get_ending()).is_equal(Campaign.Ending.SAVED)


func _kept_starts() -> Dictionary:
	return SaveGame.read_campaign().get("starts", {})
