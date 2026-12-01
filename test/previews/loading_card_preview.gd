extends Node
## A level's loading screen part way through loading, for capturing it (SceneFlow shows it
## only for a moment). `uv run tools/check.py capture
## res://test/previews/loading_card_preview.tscn`; with `-- 2` or `-- 3` it shows that
## level, and with `-- loaded` it shows the Start button the card waits on once loaded.
## It uses a test's own save files, as a player new to the level: it shows the level's first
## tip. With `-- returning` the player has finished every level, so it shows any tip.

const LEVELS: Array[String] = [
	"res://shared/level_art/level_1.tres",
	"res://shared/level_art/level_2.tres",
	"res://shared/level_art/level_3.tres",
]


func _enter_tree() -> void:
	SaveGame.use_test_files("loading_card_preview")
	SaveGame.delete()
	if "returning" in OS.get_cmdline_user_args():
		SaveGame.write_campaign({"done": LEVELS.size()})


func _exit_tree() -> void:
	SaveGame.use_player_files()


func _ready() -> void:
	var level := LEVELS[0]
	for number: int in [2, 3]:
		if str(number) in OS.get_cmdline_user_args():
			level = LEVELS[number - 1]
	var card := $LoadingCard as LoadingCard
	card.show_level(load(level))
	card.set_progress(0.45)
	if "loaded" in OS.get_cmdline_user_args():
		card.wait_for_start()
