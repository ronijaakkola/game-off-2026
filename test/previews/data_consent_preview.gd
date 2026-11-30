extends Node
## The main menu on the web the first time, for watching the data consent dialog come in
## and go: the title card, then on a click the dialog, which only a web build that can go
## online opens, and on Start the menu. With `-- click` it starts at once, for `uv run
## tools/check.py capture res://test/previews/data_consent_preview.tscn -- click`, and with
## `-- unticked` as well the box is unticked.


func _ready() -> void:
	var menu := $MainMenu as Control
	var title := menu.find_child("TitleCard") as TitleCard
	var dialog := menu.find_child("DataConsent") as DataConsent
	# The menu's screens warm up first, and without the title card showing the menu pans
	# back to the bus as they do ([method MenuScreen._warm_up]).
	for i: int in 3:
		await get_tree().process_frame
	(menu.find_child("Background") as MenuBackground).show_half(true)
	for row: Control in [menu.find_child("LogoMargin")] + menu.find_child("Items").get_children():
		row.modulate.a = 0.0
	# As the main menu does where the game can go online.
	title.started.disconnect(Callable(menu, &"_on_title_card_started"))
	title.started.connect(
		func() -> void:
			title.leave()
			dialog.open()
			if "unticked" in OS.get_cmdline_user_args():
				(dialog.find_child("ShareButton") as Button).button_pressed = false
	)
	title.open()
	if "click" in OS.get_cmdline_user_args():
		title.started.emit()
