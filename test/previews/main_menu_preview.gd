extends Node
## The main menu with made-up campaign progress, for capturing its screens. `uv run
## tools/check.py capture res://test/previews/main_menu_preview.tscn`, with any of these
## after `--`: `progress` (Level 1 done, Level 2 in progress), `campaign`, `settings`,
## `controls`, `credits`, and with `campaign`, `restart` or `level1` (Level 1 picked), or
## with `credits`, `guest` (Henna squeezes into Sami's photo at once) or `poke` (Roni and
## Sami are tapped until annoyed, Marko once), `playtesters` (the Playtesters button is
## pressed 1.5 s in), `team` after it (and Team 1.5 s after that) or `full` (14 made-up
## playtesters, two full rows). With `back`, the screen goes back to the
## menu 1.5 s in, and with `settings progress reset back` the campaign is reset first, as
## its hold-to-reset button does.
## It uses a test's own save files, so the player's stay as they are.


func _enter_tree() -> void:
	var args := OS.get_cmdline_user_args()
	SaveGame.use_test_files("main_menu_preview")
	SaveGame.delete()
	if "progress" in args:
		SaveGame.write({SavedStarMap.KEY: SavedStarMap.make(2, false, "Lyra")})
		SaveGame.write_campaign({"done": 1, "starts": {}})


# Presses the menu's own buttons, so a capture shows the screens' transitions too.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	# As a player would, after the screens' warm-up frame.
	await get_tree().process_frame
	await get_tree().process_frame
	if "campaign" in args:
		var campaign := $MainMenu.find_child("CampaignScreen")
		var opener := "LevelsButton" if "progress" in args else "PlayButton"
		($MainMenu.find_child(opener) as Button).pressed.emit()
		if "level1" in args:
			(campaign.find_child("Cards").get_child(0) as Button).grab_focus()
		if "restart" in args:
			(campaign.find_child("RestartButton") as Button).pressed.emit()
	elif "settings" in args:
		($MainMenu.find_child("SettingsButton") as Button).pressed.emit()
	elif "controls" in args:
		($MainMenu.find_child("ControlsButton") as Button).pressed.emit()
	elif "credits" in args:
		($MainMenu.find_child("CreditsButton") as Button).pressed.emit()
		if "guest" in args:
			($MainMenu.find_child("Guest", true, false) as CreatorGuest).visit()
		if "poke" in args:
			_poke()
		if "full" in args:
			var names: Array[String] = []
			for i: int in 14:
				names.append("Tester %d" % (i + 1))
			($MainMenu.find_child("Grid", true, false) as PlaytesterGrid).show_names(names)
		for arg: String in ["playtesters", "team"]:
			if arg in args:
				await get_tree().create_timer(1.5).timeout
				($MainMenu.find_child("PlaytestersButton") as Button).pressed.emit()
	if "reset" in args:
		await get_tree().create_timer(1.0).timeout
		($MainMenu.find_child("ResetCampaignButton") as HoldButton).confirmed.emit()
	if "back" in args:
		await get_tree().create_timer(1.5).timeout
		for screen: MenuScreen in $MainMenu.find_children("*", "MenuScreen", true, false):
			if screen.visible:
				screen.close()


func _poke() -> void:
	var screen := $MainMenu.find_child("CreditsScreen")
	var cards := screen.find_child("Cards").get_children()
	for i: int in cards.size():
		var card := cards[i] as CreatorCard
		var taps := (
			1 if card.creator == CreatorPortrait.Creator.MARKO else CreatorReply.ANNOYED_FROM
		)
		for tap: int in taps:
			card.photo_tapped.emit(0.25)


func _exit_tree() -> void:
	SaveGame.use_player_files()
