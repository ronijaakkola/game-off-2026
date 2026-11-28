class_name EndScreen
extends Control
## The end screen, once the player has made the last choice: kill The Boss or save them.
## Three steps over the ending's picture, which holds still with its shade while the words
## change: the ending, with what the other players chose, then the credits, then a thank-you.
## Everything at the left leans as the main menu's plates do ([SlantColumn]). The light plate
## at the bottom of the lean holds still on all three and keeps focus: Continue moves on, and
## on the thank-you it is Main menu. On each Continue the step's rows leave and the next
## step's come in as the menus' screens swap ([method MenuScreen.stagger]).

enum Ending { KILLED = 0, SAVED = 1 }
enum Step { ENDING = 0, CREDITS = 1, THANKS = 2 }

const MAIN_MENU_SCENE := "res://ui/main_menu/main_menu.tscn"
## Seconds after a choice's plate starts coming in that its fill starts, so the two read as
## one movement.
const FILL_DELAY := 0.18
const MAIN_MENU_ICON := preload("res://ui/icons/house.svg")
## The ending's picture: stand-ins, the levels' loading pictures, until each ending has its
## own render.
const PICTURES: Dictionary[Ending, Texture2D] = {
	Ending.KILLED: preload("res://shared/level_art/level_1_loading.jpg"),
	Ending.SAVED: preload("res://shared/level_art/level_2_loading.jpg"),
}
const HEADLINES: Dictionary[Ending, String] = {
	Ending.KILLED: "You became The Boss",
	Ending.SAVED: "You started your own company",
}
## What happened next, a line each, as each leans a step left of the one above. Placeholders.
const EPILOGUES: Dictionary[Ending, String] = {
	Ending.KILLED:
	(
		"With The Boss gone, the board promoted the only other\n"
		+ "person in the room. The buses run on your word now."
	),
	Ending.SAVED:
	(
		"You got The Boss out in one piece and went back to\n"
		+ "driving. A few years on, you opened a bus company of\n"
		+ "your own."
	),
}

## Which ending the player chose.
@export var ending := Ending.KILLED
## The share of players who killed The Boss, from 0 to 1, from the online stats; below 0 while
## there are none, which leaves the choices out. A stand-in until the stats are wired.
@export var killed_share := 0.62

var _step := Step.ENDING
var _motion: Tween


func _ready() -> void:
	(%Picture as TextureRect).texture = PICTURES[ending]
	(%Headline as Label).text = HEADLINES[ending]
	var lines := EPILOGUES[ending].split("\n")
	var labels: Array[Label] = [%Line1, %Line2, %Line3]
	for i: int in labels.size():
		# A line left empty still takes its room, so the choices stay where they are.
		labels[i].text = lines[i] if i < lines.size() else ""
	_show_choices()
	var studio := %Studio as CreatorStudio
	studio.shoot([%Roni, %Marko, %Sami] as Array[CreatorCard])
	studio.set_shown(false)
	for step: Step in Step.values():
		for row: Control in _rows(step):
			row.modulate.a = 0.0
	_go_to(Step.ENDING)
	# Deferred, as the grab_focus docs advise for a call from _ready().
	FocusRing.grab.call_deferred(%ContinueButton)


func _show_choices() -> void:
	var shown := killed_share >= 0.0
	(%ChoicesHeading as Control).visible = shown
	(%Kill as Control).visible = shown
	(%Save as Control).visible = shown
	if shown:
		(%Kill as ChoicePlate).show_choice("killed The Boss", killed_share, ending == Ending.KILLED)
		(%Save as ChoicePlate).show_choice(
			"saved The Boss", 1.0 - killed_share, ending == Ending.SAVED
		)


# Brings [param step]'s rows in from the right, after every other step's rows still showing
# have left to the left. A Continue pressed midway turns each row round from where it is:
# one still coming in goes back out to the right, the way it came.
func _go_to(step: Step) -> void:
	var leaving: Array[Control] = []
	var turning: Array[Control] = []
	for other: Step in Step.values():
		if other == step:
			continue
		for row: Control in _rows(other):
			if other == _step and row.modulate.a < 1.0:
				turning.append(row)
			elif row.modulate.a > 0.0:
				leaving.append(row)
	_step = step
	var entering := _rows(step)
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel()
	var left := MenuScreen.stagger(_motion, leaving, -1.0, 0.0, false)
	left = maxf(left, MenuScreen.stagger(_motion, turning, 1.0, 0.0, false))
	leaving.append_array(turning)
	if not leaving.is_empty():
		_motion.tween_callback(_hand_over.bind(step)).set_delay(left)
	else:
		_hand_over(step)
	var done := MenuScreen.stagger(_motion, entering, 1.0, left, true)
	if step == Step.ENDING:
		for plate: ChoicePlate in [%Kill, %Save]:
			if plate.visible:
				var start := left + entering.find(plate) * MenuScreen.ENTER_STAGGER
				plate.fill(start + FILL_DELAY)
	if step != Step.CREDITS:
		_motion.tween_callback((%Studio as CreatorStudio).set_shown.bind(false)).set_delay(done)


# Once the rows on screen have left: the portraits live only for the credits, and the light
# plate names where it goes on the thank-you.
func _hand_over(step: Step) -> void:
	if step == Step.CREDITS:
		(%Studio as CreatorStudio).set_shown(true)
	if step == Step.THANKS:
		var button := %ContinueButton as Button
		button.text = "Main menu"
		button.icon = MAIN_MENU_ICON
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


# [param step]'s rows shown, top to bottom. The gaps between them are plain Controls, which
# don't move.
func _rows(step: Step) -> Array[Control]:
	var column: Control = [%EndingRows, %CreditsRows, %ThanksRows][step]
	var rows: Array[Control] = []
	for child: Control in column.get_children():
		if child.visible and child.get_class() != &"Control":
			rows.append(child)
	return rows


func _on_continue_button_pressed() -> void:
	if _step == Step.THANKS:
		SceneFlow.go_to(MAIN_MENU_SCENE)
		return
	_go_to((_step + 1) as Step)
