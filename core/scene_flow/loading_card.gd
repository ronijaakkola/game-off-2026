class_name LoadingCard
extends Control
## A level's loading screen: the level's picture over the whole screen, and along the
## bottom its name, a tip, and the HUD's route line as the loading bar, the bus marker
## riding it from one of the level's planets to another. [SceneFlow] shows it while a level
## loads. Nothing on it moves but the marker. Once loaded, [method wait_for_start] swaps the
## bar for a Start button under the name, so the player can read the tip and start when ready.

## Tips any level's loading screen shows, as well as the level's own. {queue_key_name} is
## the key that adds a stop to the route, as the player's browser has it ([QueueKey]).
const TIPS: Array[String] = [
	"Flying close to the star heats the bus. Steer away before it overheats.",
	"Refuel while docked before a long trip. An empty tank means paying for a tow.",
	"You can change your route mid-flight. This can be useful for quick changes of plans.",
	"Hold {queue_key_name} while setting a route to queue several stops in a row. Smart!",
	"Hold the right mouse button on empty space to steer the bus by hand.",
	"Passengers do not lose happiness on planets. Use the time to plan your route carefully.",
	"Waiting at a planet does not make new passengers appear. Better keep the bus moving!",
	"An open request decreases a passenger's happiness fast. Serve it as soon as possible.",
	(
		"A five-star ride may bring that passenger back as a returning passenger. "
		+ "They will pay more."
	),
	"Remember to check for new upgrades often. They are the best way to use your credits.",
	"Drifting capsules in space can be a quick source for extra credits and resources.",
	"Rumor has it that someone likes to travel inside those space capsules.",
	(
		"You can always restart the current level without losing your progress "
		+ "from previous levels."
	),
]

## Seconds the Start button takes to appear, and the pixels it drops into place meanwhile.
const START_SECONDS := 0.2
const START_DROP := 6.0

# The tip shown last, so the next loading screen shows another.
static var _last_tip := ""

var _level: Level
var _appear: Tween


## Shows [param level]: loads its picture, and picks a tip.
func show_level(level: Level) -> void:
	_level = level
	(%LoadingLabel as Label).text = "Loading…"
	(%Bar as Control).show()
	var start := %StartButton as Button
	start.hide()
	_settle()
	(%Picture as TextureRect).texture = load(level.picture)
	(%Title as Label).text = level.title
	(%FromPlanet as PlanetIcon).show_color(level.from_planet_color)
	(%ToPlanet as PlanetIcon).show_color(level.to_planet_color)
	(%TipBody as Label).text = _pick_tip(level)
	set_progress(0.0)


## Moves the bus marker to [param progress] of the way along the bar, 0 to 1.
func set_progress(progress: float) -> void:
	(%Loaded as Control).size_flags_stretch_ratio = progress
	(%Left as Control).size_flags_stretch_ratio = 1.0 - progress


## Swaps the bar for the Start button, and "Loading…" for the level's number, at once.
func show_start() -> void:
	(%LoadingLabel as Label).text = "Level %d" % Campaign.number(_level)
	(%Bar as Control).hide()
	(%StartButton as Control).show()


## Swaps the bar for the Start button, focused, and "Loading…" for the level's number, and
## returns once the player presses it. The button drops into place as it fades in; under
## Reduce motion it only fades. A button [method show_start] has shown already stays put.
func wait_for_start() -> void:
	var start := %StartButton as Button
	if not start.visible:
		show_start()
		_drop_in(start)
	FocusRing.grab(start)
	await start.pressed


func _drop_in(start: Button) -> void:
	_settle()
	start.modulate.a = 0.0
	_appear = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_appear.tween_property(start, ^"modulate:a", 1.0, START_SECONDS)
	if not Settings.reduce_motion:
		var rest := start.position.y
		start.position.y = rest - START_DROP
		_appear.tween_property(start, ^"position:y", rest, START_SECONDS)


# Ends a drop still under way with the button where it rests: killed part way, the tween
# would leave it high, and the next drop would start from there.
func _settle() -> void:
	if _appear and _appear.is_valid():
		_appear.custom_step(START_SECONDS)
		_appear.kill()


## Lets go of the picture, so it isn't kept in memory while the game plays.
func clear() -> void:
	(%Picture as TextureRect).texture = null


# The level's first tip while it is owed, else one of the rest, never the one shown last.
func _pick_tip(level: Level) -> String:
	var tips: Array[String] = TIPS.duplicate()
	tips.append_array(Array(level.tips))
	if not level.first_tip.is_empty():
		if Campaign.owes_first_tip(level):
			Campaign.mark_first_tip_shown(level)
			tips = [level.first_tip]
		else:
			tips.append(level.first_tip)
	if tips.size() > 1:
		tips.erase(_last_tip)
	_last_tip = tips.pick_random()
	return _last_tip.format({"queue_key_name": QueueKey.get_label()})
