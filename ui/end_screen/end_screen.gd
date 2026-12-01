class_name EndScreen
extends Control
## The end screen, once the player has made the last choice: kill The Boss or save them.
## Three steps over the ending's picture, which holds still with its shade while the words
## change: the ending, with what the other players chose, then the credits, then a thank-you.
## Everything at the left leans as the main menu's plates do ([SlantColumn]). The light plate
## at the bottom of the lean holds still on all three and keeps focus: Continue moves on, and
## on the thank-you it is Main menu. On each Continue the step's rows leave and the next
## step's come in as the menus' screens swap ([method MenuScreen.stagger]).
## It shows the ending the campaign's record keeps ([method Campaign.get_ending]). The game
## comes here through black ([HeadquartersEnding]), so the screen opens black too: the
## picture comes out of it first, and the rows and the light plate come in only after.

enum Step { ENDING = 0, CREDITS = 1, THANKS = 2 }
## Where the online stats on what the other players chose stand.
enum Stats {
	## The numbers are on their way.
	WAITING = 0,
	## They came: [member killed_share] holds them.
	SHARED = 1,
	## Too few players have got this far for a share to mean anything.
	TOO_FEW = 2,
	## They couldn't be fetched: offline, or the stats service is down.
	UNREACHABLE = 3,
	## The player doesn't share their gameplay data, so the game doesn't ask.
	NOT_SHARING = 4,
}

const MAIN_MENU_SCENE := "res://ui/main_menu/main_menu.tscn"
## The ending's song: it starts as the screen opens and plays on through the main menu, which
## leaves it alone, until another track takes over or the game is restarted.
const MUSIC_PATH := "res://ui/audio/ending.tres"
## Seconds it takes to come in over the track before it, under the black the screen opens on.
const MUSIC_FADE_SECONDS := 2.5
## Seconds after a choice's plate starts coming in that its fill starts, so the two read as
## one movement.
const FILL_DELAY := 0.18
## Seconds the picture takes to come out of black as the screen opens.
const PICTURE_SECONDS := 1.2
const MAIN_MENU_ICON := preload("res://ui/icons/house.svg")
const CHOICES_HEADING := "What other players chose"
## The fewest players who must have made the last choice, this one among them, for the
## shares to show.
const MIN_VOTES := 3
## The choices' heading, where the stats leave the plates without numbers.
const STATS_HEADINGS: Dictionary[Stats, String] = {
	Stats.TOO_FEW: "You're one of the first to get this far",
	Stats.UNREACHABLE: "Couldn't load what other players chose",
	Stats.NOT_SHARING: "Share gameplay data in Settings to see what others chose",
}
## The ending's picture: the left half of its render, with the bus at Horizon's black hole.
const PICTURES: Dictionary[Campaign.Ending, Texture2D] = {
	Campaign.Ending.KILLED: preload("res://ui/end_screen/ending_killed.jpg"),
	Campaign.Ending.SAVED: preload("res://ui/end_screen/ending_saved.jpg"),
}
const HEADLINES: Dictionary[Campaign.Ending, String] = {
	Campaign.Ending.KILLED: "You became The Boss",
	Campaign.Ending.SAVED: "You started your own company",
}
## What happened next, a line each, as each leans a step left of the one above. Placeholders.
const EPILOGUES: Dictionary[Campaign.Ending, String] = {
	Campaign.Ending.KILLED:
	(
		"With The Boss gone, the board promoted the only other\n"
		+ "person in the room. The buses run on your word now.\n"
		+ "But you wonder when the board will call for you, too."
	),
	Campaign.Ending.SAVED:
	(
		"You got The Boss out in one piece and went back to\n"
		+ "driving. A few years on, you opened a bus company of\n"
		+ "your own."
	),
}

## Whether the screen asks how many players made each choice ([EndingVotes]) as it opens.
## A preview turns it off to show numbers of its own.
@export var asks_online := true
## Where the stats stand as the screen opens; [method show_stats] changes it later.
@export var stats := Stats.WAITING
## The share of players who killed The Boss, from 0 to 1, while [member stats] is SHARED.
@export var killed_share := 0.0

# The ending shown: the one the record keeps, or with none, as a scene run on its own has,
# The Boss killed.
var _ending := Campaign.Ending.KILLED
var _step := Step.ENDING
# Whether the light plate says Main menu yet: it does once the credits have left, and a
# press before then does nothing, so a quick second one never skips the thank-you.
var _offers_main_menu := false
var _motion: Tween


func _ready() -> void:
	if Campaign.get_ending() != Campaign.Ending.NONE:
		_ending = Campaign.get_ending()
	(%Picture as TextureRect).texture = PICTURES[_ending]
	(%Headline as Label).text = HEADLINES[_ending]
	var lines := EPILOGUES[_ending].split("\n")
	var labels: Array[Label] = [%Line1, %Line2, %Line3]
	for i: int in labels.size():
		# A line left empty still takes its room, so the choices stay where they are.
		labels[i].text = lines[i] if i < lines.size() else ""
	# Where the game could go online but the player said no, it says how to see the numbers.
	var declined := Online.can_go_online() and not Settings.share_gameplay_data
	if asks_online and declined:
		stats = Stats.NOT_SHARING
	_show_choices()
	var studio := %Studio as CreatorStudio
	studio.shoot([%Roni, %Marko, %Sami] as Array[CreatorCard])
	studio.set_shown(false)
	for step: Step in Step.values():
		for row: Control in _rows(step):
			row.modulate.a = 0.0
	(%ContinueButton as Control).hide()
	Audio.late_music.play(MUSIC_PATH, MUSIC_FADE_SECONDS)
	_open()
	if asks_online and not declined:
		_ask_votes()


# Once the scene change has lifted its own black, the picture comes out of this screen's,
# then the ending's rows come in with the light plate after them, which takes focus.
func _open() -> void:
	while SceneFlow.is_busy():
		await get_tree().process_frame
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(%Black, ^"modulate:a", 0.0, PICTURE_SECONDS)
	await fade.finished
	(%Black as Control).hide()
	_go_to(Step.ENDING)
	FocusRing.grab(%ContinueButton)


## Shows where the stats stand, with [param share] of players who killed The Boss when
## [param state] is SHARED. Numbers that come while the ending shows fill in as they do on
## entry.
func show_stats(state: Stats, share := 0.0) -> void:
	stats = state
	killed_share = share
	_show_choices()
	if _step == Step.ENDING:
		for plate: ChoicePlate in [%Kill, %Save]:
			plate.fill(0.0)


# Asks how many players made each choice, the player's own counted at the choice, and shows
# their shares. The answer may come after the screen has gone.
func _ask_votes() -> void:
	var votes := await EndingVotes.count()
	if not is_inside_tree():
		return
	var total := votes.x + votes.y
	if votes.x < 0:
		show_stats(Stats.UNREACHABLE)
	elif total < MIN_VOTES:
		show_stats(Stats.TOO_FEW)
	else:
		show_stats(Stats.SHARED, float(votes.x) / total)


# Both plates show whatever the stats, so the light plate under them never moves.
func _show_choices() -> void:
	(%ChoicesHeading as Label).text = STATS_HEADINGS.get(stats, CHOICES_HEADING)
	var kill := %Kill as ChoicePlate
	var save := %Save as ChoicePlate
	var dash := stats not in [Stats.TOO_FEW, Stats.NOT_SHARING]
	kill.show_choice("killed The Boss", _ending == Campaign.Ending.KILLED, dash)
	save.show_choice("saved The Boss", _ending == Campaign.Ending.SAVED, dash)
	if stats == Stats.SHARED:
		kill.show_share(killed_share)
		save.show_share(1.0 - killed_share)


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
	# The light plate comes in once, after the ending's rows as the screen opens.
	var button := %ContinueButton as Control
	if not button.visible:
		button.modulate.a = 0.0
		button.show()
		entering.append(button)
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
		_offers_main_menu = true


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
		if _offers_main_menu:
			SceneFlow.go_to(MAIN_MENU_SCENE)
		return
	_go_to((_step + 1) as Step)
