extends Node
## The end screen, for capturing its steps. `uv run tools/check.py capture
## res://test/previews/end_screen_preview.tscn`, with any of these after `--`: `saved` (the
## player saved The Boss; else they killed them), `few`, `unreachable` or `waiting`
## (where the stats on the other players' choices stand; with `waiting`, the numbers arrive
## 1.5 s in), `credits` or `thanks` (Continue pressed once or twice, 1 s apart, or
## with `quick`, 0.2 s apart, so the second press turns the rows round midway), and with
## `credits`, `guest` (Henna squeezes into Sami's photo at once).

const END_SCREEN := preload("res://ui/end_screen/end_screen.tscn")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var screen := END_SCREEN.instantiate() as EndScreen
	screen.ending = EndScreen.Ending.SAVED if "saved" in args else EndScreen.Ending.KILLED
	if "saved" in args:
		screen.killed_share = 0.91
	if "few" in args:
		screen.stats = EndScreen.Stats.TOO_FEW
	elif "unreachable" in args:
		screen.stats = EndScreen.Stats.UNREACHABLE
	elif "waiting" in args:
		screen.stats = EndScreen.Stats.WAITING
	add_child(screen)
	if "waiting" in args:
		await get_tree().create_timer(1.5).timeout
		screen.show_stats(EndScreen.Stats.SHARED, screen.killed_share)
	var presses := 2 if "thanks" in args else 1 if "credits" in args else 0
	for i: int in presses:
		await get_tree().create_timer(0.2 if i > 0 and "quick" in args else 1.0).timeout
		(screen.find_child("ContinueButton") as Button).pressed.emit()
	if "guest" in args:
		(screen.find_child("Guest", true, false) as CreatorGuest).visit()
