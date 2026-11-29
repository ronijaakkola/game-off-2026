extends Node
## The game started in Horizon, the company headquarters' system round a black hole,
## docked at its one planet, Terminus, to play it (F6) or capture it: the Eclipse colours,
## the hole's disc and the light bending round it. After `--`: `wide` pulls the camera back
## over the whole system and `near` looks at the hole up close; `off`, `soft` and `strong`
## set how hard the light bends, `off` leaving the picture unbent: `capture <this scene>
## -- near strong`. `fly` flies the bus from Terminus to a point by the hole, where its
## readouts scramble. `scramble` widens the heat zone past Terminus, so the readouts
## scramble from the start.
## The way there ([HeadquartersTrip]) starts in Vela instead, docked at Giant with the
## stargate built and The Boss's things fetched: `call` has The Boss's transmission open
## 3 s in; `reveal` has it answered already and opens the star chart, where the star grows
## in; `jump` then jumps there, to Terminus. `flags` is `reveal` with the things still to
## fetch, so every star with something to do has its flag.
## What follows the arrival ([HeadquartersSearch]) starts docked at Terminus: `search` has
## The Boss's transmission open 2 s in; `spot` has it answered already, with the spot
## marked beside the hole; `ceo` then flies the bus into the spot, where the CEO calls.
## `choice` flies there too and opens the last choice ([HeadquartersEnding]) in place of
## the CEO's call; `kick` and `flee` then pick an ending by themselves. With `here` they
## skip the flight, and it all plays docked at Terminus.

const WIDE_DISTANCE := 50.0
const NEAR_DISTANCE := 20.0
## Where `fly` sends the bus, from the hole: inside its hot zone.
const FLY_TO := Vector3(-4.0, 0.0, 2.5)
## How far `scramble` makes the hot zone reach: past Terminus.
const SCRAMBLE_RADIUS := 20.0
## How hard the light bends, by the name after `--`.
const STRENGTHS: Dictionary[String, float] = {"off": 0.0, "soft": 1.5, "strong": 6.0}
const TRIP_ARGS: Array[String] = ["call", "reveal", "jump", "flags"]
const SEARCH_ARGS: Array[String] = ["search", "spot", "ceo", "choice", "kick", "flee"]
## Seconds the choice shows before `kick` or `flee` picks.
const PICK_SECONDS := 2.5


# Before the solar system's own, so it starts the run where the preview plays.
func _enter_tree() -> void:
	var horizon := find_child("Horizon") as StarSystem
	var start := (find_child("Giant") as Planet) if _is_trip() else horizon.home
	(find_child("Bus") as FrameshiftBus).start_planet = start
	if "scramble" in OS.get_cmdline_user_args():
		horizon.zone_radius = SCRAMBLE_RADIUS * 2.0
		horizon.hot_zone_radius = SCRAMBLE_RADIUS


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	if _is_trip():
		_play_trip(args)
		return
	if SEARCH_ARGS.any(func(arg: String) -> bool: return arg in args):
		_play_search(args)
	var rig := find_child("CameraRig") as CameraRig
	var horizon := (find_child("StarMap") as StarMap).get_current()
	var lens := horizon.find_child("Lens") as BlackHoleLens
	for arg: String in args:
		if arg in STRENGTHS:
			lens.strength = STRENGTHS[arg]
	if "fly" in args:
		var bus := find_child("Bus") as FrameshiftBus
		bus.plot_course(RouteStop.at_point(horizon.global_position + FLY_TO))
		bus.frameshift_held = true
	if "wide" in args or "near" in args:
		rig.set_distance(WIDE_DISTANCE if "wide" in args else NEAR_DISTANCE)
		rig.move_to(horizon.global_position)


func _is_trip() -> bool:
	return TRIP_ARGS.any(func(arg: String) -> bool: return arg in OS.get_cmdline_user_args())


# The way to the headquarters, from The Boss's things fetched on.
func _play_trip(args: PackedStringArray) -> void:
	(find_child("FirstShiftCall") as FirstShiftCall).cancel()
	(find_child("Hud") as HudLayout).reveal_all()
	# Every star the bus has been to by then, so the chart is as the player has it.
	var map := find_child("StarMap") as StarMap
	map.restore(SavedStarMap.make(3, false, "Sol", 3), find_child("Giant") as Planet)
	var done := {"state": Goal.State.COMPLETED}
	var pick_up := find_child("BossPickUp") as BossPickUp
	var fetched := [] if "flags" in args else [done, done]
	pick_up.load_save({"stage": BossPickUp.Stage.BUILT, "goals": fetched})
	if "call" in args:
		return
	var trip := find_child("HeadquartersTrip") as HeadquartersTrip
	trip.load_save({"stage": HeadquartersTrip.Stage.SENT})
	var travel := find_child("StarTravel") as StarTravel
	await travel.open()
	if "jump" in args:
		travel._star = map.headquarters
		travel._on_jump_pressed()


# What follows the arrival, from the bus docked at Terminus on.
func _play_search(args: PackedStringArray) -> void:
	(find_child("FirstShiftCall") as FirstShiftCall).cancel()
	(find_child("Hud") as HudLayout).reveal_all()
	var done := {"state": Goal.State.COMPLETED}
	var pick_up := find_child("BossPickUp") as BossPickUp
	pick_up.load_save({"stage": BossPickUp.Stage.BUILT, "goals": [done, done]})
	var trip := find_child("HeadquartersTrip") as HeadquartersTrip
	trip.load_save({"stage": HeadquartersTrip.Stage.ARRIVED})
	if "search" in args:
		return
	var search := find_child("HeadquartersSearch") as HeadquartersSearch
	search.load_save({"stage": HeadquartersSearch.Stage.SEARCHING})
	var ends := "choice" in args or "kick" in args or "flee" in args
	var bus := find_child("Bus") as FrameshiftBus
	var here := "here" in args
	if ends and here:
		pass
	elif ends:
		# Straight there and fast, since only what happens in the spot is to show.
		bus.fly_in(RouteStop.at_point(search.get_spot()), bus.max_speed * 4.0, true)
	elif "ceo" in args:
		var hole := (find_child("StarMap") as StarMap).headquarters.global_position
		# Round the hole, not at it.
		bus.plot_course(RouteStop.at_point(hole + Vector3(-7.0, 0.0, -4.0)))
		bus.plot_course(RouteStop.at_point(search.get_spot()), true)
		bus.frameshift_held = true
	if not ends:
		return
	# In the spot, the choice opens in place of the CEO's call.
	while not here and search._notice == null:
		await get_tree().process_frame
	if not here:
		search._notice.dismiss()
		search._notice = null
	else:
		# Once the scene has settled.
		await get_tree().create_timer(2.0).timeout
	(find_child("HeadquartersEnding") as HeadquartersEnding).ask()
	if "choice" in args:
		return
	var panel := find_child("ChoicePanel") as ChoicePanel
	while not panel.is_open():
		await get_tree().process_frame
	await get_tree().create_timer(PICK_SECONDS).timeout
	panel.choose("kick" in args)
