extends GdUnitTestSuite
## The HUD says it is revealing while the bus bars fade back in, as it does for the panels,
## so no feature hint opens on bars that aren't in place yet.

const SCENE := "res://game/solar_system/solar_system.tscn"


func before() -> void:
	SaveGame.use_test_files("hud_layout")
	SaveGame.mark_tutorial_done()


func after() -> void:
	SaveGame.use_player_files()


func test_is_revealing_while_the_bars_come_back() -> void:
	var runner := scene_runner(SCENE)
	await runner.simulate_frames(2)
	var hud := runner.find_child("Hud") as HudLayout
	await hud.hide_all()

	hud.reveal_bars()

	assert_bool(hud.is_revealing()).is_true()
	await assert_func(hud, "is_revealing").wait_until(2000).is_false()
