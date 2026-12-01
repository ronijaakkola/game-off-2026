extends Node
## The solar system with a planet open and passengers waiting there, for capturing the
## planet's panel and the camera framing the planet beside it. Terra, unless a planet's
## name follows `--`: `uv run tools/check.py capture <this scene> -- Giant`. `-- Bus` opens
## the bus instead, with +20 % top speed, -20 % fuel tank and +1 seat, so its rows show a
## bonus, a penalty and a seat, and the fuel forecast trait. `-- Forecast` opens nothing,
## and gives the bus the fuel forecast, waiting markers and station cameras traits, a
## course by Giant to Terra and lines of one, two and three, so the forecast shows over
## Terra, each leg's cost over it and the dots under the names; `hover` puts the pointer on
## Giant, so its line shows as photos, and `hover leave` takes it off again after 40 frames.
## `space` starts the course with a point in space, so its diamond shows, and `fly` sends the
## bus off on it.
## `chime` leaves out the station cameras, so the hover shows how many wait in a tooltip.
## `-- Fuel` opens nothing and shows the tutorial's fuel card on the dock panel's fuel row,
## with the pointer that shows the hold on the fuel button.
## `-- Trip`
## opens nothing, puts two passengers in line at Ember, where the bus is docked, boards one
## going where the first one is, so their row shows "1 aboard", and pins the first one's
## row in the dock panel, so their trip arc shows. `-- Research` opens the research screen
## on every tree, with a few upgrades of each researched, credits and points to spend on
## some of the rest, and the pointer over one the player can research so its card shows.
## `-- Research promoted` opens the second stage too, `grant` gives the bus the Research
## grant, with credits for two of its points, so its buttons show, and `buy` or `sell` presses
## one, `plain` leaves out the tooltip,
## `lacking` hovers one the player can't afford instead, `hold`
## presses the upgrade down and keeps it held, so its fill sweeps up (`--frames 40` shows
## it part way), and
## `dock` gives Ember, where the bus is docked, a lab and opens nothing, so the dock panel
## shows its Research button; `rich` gives credits and points too, so its outline and dot show,
## and `guide` starts the research guide, on the research points (about frame 80);
## `guide button` goes on to the Research button (about frame 200) and `guide upgrade` to
## the research screen (about frame 550), where `poor` starts with too few
## credits for any upgrade, so the lab tops them up, and `close` puts the pointer on the
## close button a second later, so its tooltip shows.
## `-- Call` gives Ember a lab and has the mechanic's first call ring as Unlock research
## does, answers it 1 s on and closes the transmission 3 s after that, so the research
## guide starts by itself (about frame 500); `--verbose` prints whether the bus is held.
## `-- Tow` opens the bus, so the camera follows it, and sends it off with fuel for eight units, so
## it runs dry and the tow is offered (about 10 s in, `--frames 660`), then requests it 2 s later;
## the whole tow takes about 32 s (`--frames 1900`).
## `-- Quick` opens nothing and shows a quick text over the bus, a remark; `gain` or `loss`
## shows that kind instead, and `quest` or `quest failed` has the quest giver take on a
## quest and end it so. It holds from about frame 20 to 80.
## `-- Flyby` opens nothing and has the quest giver take on a fly past quest about Terra, or
## the planet named after it, so its zone shows round the planet and its row in the panel.
## `pointed` has the pointer on that row, so the zone pulses, and `hint` lets the quests
## feature hint show on it, about 0.9 s in (`--frames 110`), if this machine never closed it.
## `-- Full` opens nothing, fills every seat and puts one in line at Ember, then clicks
## their Board button once the dock panel has slid in, so the bus full notice shows.
## `-- PickUp` opens nothing and shows a pick-up marker over Terra, or the planet named
## after it, as it grows in (`--frames 20` shows it settled); `open` puts the pointer on
## the planet a moment later, so the card opens to the name; `lab` shows the lab badges
## too, so the lab's tooltip opens above the marker (`--frames 90`), and `leave` takes it
## away again 0.5 s in, so it shrinks out over frames 30 to 39.
## `-- FiveStars` opens nothing, 1 s in seats three passengers going to Ember, where the
## bus is docked, and 1.5 s later starts a stop there, two of them so happy they rate it
## five stars and one three, so "Five stars!" stamps over the bus twice and their stars
## cheer on their cards (about frames 150 to 330).
## `-- Shield` opens the bus and raises its shield 1.5 s in; `drop` lowers it 1 s later,
## and `fly` sends the bus off first, so the shield shows round its thrusters' exhaust.
## The frame each lands on moves with how long the scene took to load, so capture past
## them (`--frames 260`) and look back through the frames.

const COMMUTER := preload("res://game/passengers/types/commuter.tres")
const TIMER := preload("res://game/bus/icons/timer.svg")
const CHECK := preload("res://shared/icons/circle_check.svg")
const FUEL := preload("res://shared/icons/fuel.svg")


func _ready() -> void:
	var system := %SolarSystem as SolarSystem
	var name_given := OS.get_cmdline_user_args()
	var planet_name := name_given[0] if not name_given.is_empty() else "Terra"
	if planet_name == "Forecast":
		var forecast_bus := system.find_child("Bus") as FrameshiftBus
		forecast_bus.get_stats().get_traits().add(BusTraits.Type.FUEL_FORECAST)
		forecast_bus.get_stats().get_traits().add(BusTraits.Type.WAITING_MARKERS)
		if "chime" not in name_given:
			forecast_bus.get_stats().get_traits().add(BusTraits.Type.STATION_CAMERAS)
		var terra := system.find_child("Terra") as Planet
		var giant := system.find_child("Giant") as Planet
		var line := system.find_child("WaitingPassengers") as WaitingPassengers
		for planet: Planet in [terra, giant, giant, giant, forecast_bus.get_docked_planet()]:
			line.add(planet)
		if "space" in name_given:
			forecast_bus.plot_course(
				RouteStop.at_point(forecast_bus.global_position + Vector3(-9.0, 0.0, 5.0))
			)
			forecast_bus.plot_course(RouteStop.at_planet(giant), true)
		else:
			forecast_bus.plot_course(RouteStop.at_planet(giant))
		forecast_bus.plot_course(RouteStop.at_planet(terra), true)
		if "fly" in name_given:
			forecast_bus.frameshift_held = true
		if "hover" in name_given:
			# With `leave`, the pointer moves off after 40 frames, so the card closes.
			var frames := 0
			while not ("leave" in name_given and frames >= 40):
				await get_tree().process_frame
				_point_at(giant)
				frames += 1
			_point_at(null)
		return
	if planet_name == "Trip":
		var trip_bus := system.find_child("Bus") as FrameshiftBus
		var line := system.find_child("WaitingPassengers") as WaitingPassengers
		line.add(trip_bus.get_docked_planet())
		line.add(trip_bus.get_docked_planet())
		# The dock panel lists the line once it has shown the planet, a frame in.
		await get_tree().process_frame
		await get_tree().process_frame
		var first := line.get_waiting(trip_bus.get_docked_planet())[0]
		var cabin := system.find_child("Cabin") as Cabin
		cabin.board(Passenger.new(COMMUTER, first.destination, 60.0, 40.0))
		var dock := system.find_child("DockPanel") as DockPanel
		dock.pin(first)
		return
	if planet_name == "Tow":
		var tow_bus := system.find_child("Bus") as FrameshiftBus
		var tank := tow_bus.get_fuel_tank()
		tank.fuel = 8.0 * tank.burn_per_unit
		system.get_ledger().credits = 60
		tow_bus.plot_course(RouteStop.at_point(tow_bus.global_position + Vector3(16.0, 0.0, 8.0)))
		tow_bus.frameshift_held = true
		system.open_bus()
		await tow_bus.ran_out_of_fuel
		await get_tree().create_timer(2.0).timeout
		(system.find_child("Notices") as NoticeStack).get_notices()[0].action_pressed.emit()
		return
	if planet_name == "Kick":
		var cabin := system.find_child("Cabin") as Cabin
		var terra := system.find_child("Terra") as Planet
		for i: int in 3:
			cabin.board(Passenger.new(COMMUTER, terra, 60.0, 40.0))
		system.open_bus()
		await get_tree().create_timer(1.0).timeout
		cabin.kick(cabin.get_passengers()[1])
		return
	if (
		planet_name
		in ["Research", "Quick", "Full", "Call", "Flyby", "PickUp", "FiveStars", "Shield", "Fuel"]
	):
		if planet_name == "Fuel":
			await _show_fuel_card(system)
		elif planet_name == "FiveStars":
			await _rate_five_stars(system)
		elif planet_name == "PickUp":
			await _show_pick_up(system, name_given)
		elif planet_name == "Call":
			await _take_mechanics_call(system)
		elif planet_name == "Research":
			await _open_research(system, name_given)
		elif planet_name == "Flyby":
			_take_on_a_flyby(system, name_given[1] if name_given.size() > 1 else "Terra")
		elif planet_name == "Quick":
			await _show_quick_text(system, name_given)
		elif planet_name == "Shield":
			await _raise_the_shield(system, name_given)
		else:
			await _board_on_a_full_bus(system)
		return
	if planet_name == "Bus":
		var bus := system.find_child("Bus") as FrameshiftBus
		var stats := bus.get_stats()
		stats.add_modifier(
			StatModifier.new(BusStats.Type.MAX_SPEED, StatModifier.Kind.PERCENT, 20.0)
		)
		stats.add_modifier(
			StatModifier.new(BusStats.Type.FUEL_CAPACITY, StatModifier.Kind.PERCENT, -20.0)
		)
		stats.add_modifier(StatModifier.new(BusStats.Type.SEATS, StatModifier.Kind.FLAT, 1.0))
		stats.get_traits().add(BusTraits.Type.FUEL_FORECAST)
		system.open_bus()
		return
	var planet := system.find_child(planet_name) as Planet
	assert(planet != null, "no planet named %s" % planet_name)
	var waiting := system.find_child("WaitingPassengers") as WaitingPassengers
	# A full line here, whoever waits elsewhere.
	waiting.max_total += waiting.max_per_planet
	for i: int in waiting.max_per_planet:
		waiting.add(planet)
	system.open_planet(planet)


# The tutorial's fuel card on the dock panel's fuel row, the tank half full and credits to
# fill it, so the button reads as it does on that step.
func _show_fuel_card(system: SolarSystem) -> void:
	var tank := (system.find_child("Bus") as FrameshiftBus).get_fuel_tank()
	tank.fuel = tank.capacity * 0.5
	system.get_ledger().credits = 300
	# The dock panel shows the planet a frame in.
	await get_tree().process_frame
	await get_tree().process_frame
	var dock := system.find_child("DockPanel") as DockPanel
	var cards := TutorialCards.new(system.find_child("GuideCard") as GuideCard)
	cards.open("REFUEL", dock.get_fuel_row(), {}, dock.get_fuel_button() as BaseButton)


func _raise_the_shield(system: SolarSystem, args: PackedStringArray) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	bus.get_stats().get_traits().add(BusTraits.Type.HEAT_SHIELD)
	system.open_bus()
	if "fly" in args:
		bus.plot_course(RouteStop.at_point(bus.global_position + Vector3(16.0, 0.0, 8.0)))
		bus.frameshift_held = true
	var shield := system.find_child("BusShield") as BusShield
	await get_tree().create_timer(1.5).timeout
	shield.raise()
	if "drop" in args:
		await get_tree().create_timer(1.0).timeout
		shield.lower()


func _open_research(system: SolarSystem, args: PackedStringArray) -> void:
	var lab := system.find_child("ResearchLab") as ResearchLab
	var research := lab.get_research()
	research.open()
	(system.find_child("DockPanel") as DockPanel).research_hidden = false
	(system.find_child("ResourceBar") as ResourceBar).research_hidden = false
	if "dock" in args:
		(system.find_child("Ember") as Planet).has_lab = true
		if "rich" in args:
			system.get_ledger().credits = 500
			system.get_ledger().earn_research(60)
		if "guide" in args:
			await _show_research_guide(system, args)
		return
	for tree: ResearchTree in lab.trees:
		for upgrade: Upgrade in tree.upgrades:
			if upgrade.tier == 0 and upgrade.column % 2 == 0:
				research.research(upgrade)
	if "promoted" in args:
		research.open_next_stage()
	var ledger := system.get_ledger()
	ledger.credits = 120
	if "grant" in args:
		var traits := (system.find_child("Bus") as FrameshiftBus).get_stats().get_traits()
		traits.add(BusTraits.Type.RESEARCH_GRANT)
		ledger.credits = 450
	ledger.earn_research(19)
	(system.find_child("ResourceBar") as ResourceBar).commit()
	lab.open_screen()
	if "buy" in args:
		lab.buy_point()
	if "sell" in args:
		lab.sell_point()
	if "plain" in args:
		return
	# Hover an upgrade the player can research once the screen has grown to full size. The
	# timer runs while the game is paused under the screen.
	await get_tree().create_timer(ResearchScreen.OPEN_SECONDS + 0.05).timeout
	var screen := system.find_child("ResearchScreen") as ResearchScreen
	for node: Node in screen.find_children("*", "UpgradeButton", true, false):
		var button := node as UpgradeButton
		var wanted := Research.State.AVAILABLE
		if "lacking" in args:
			wanted = Research.State.UNAFFORDABLE
		if button.get_state() == wanted:
			if "hold" in args:
				_press(button)
			button.mouse_entered.emit()
			return


func _show_research_guide(system: SolarSystem, args: PackedStringArray) -> void:
	system.get_ledger().credits = 20 if "poor" in args else 300
	system.get_ledger().earn_research(10)
	(system.find_child("ResourceBar") as ResourceBar).commit()
	(system.find_child("ResearchGuide") as ResearchGuide).start()
	if "button" not in args and "upgrade" not in args:
		return
	# The timers run while the game is paused under the card.
	await get_tree().create_timer(2.5).timeout
	(system.find_child("GuideCard") as GuideCard).acknowledged.emit()
	if "upgrade" in args:
		await get_tree().create_timer(1.5).timeout
		# A real click, so it shows the button takes one over the paused game.
		var dock := system.find_child("DockPanel") as DockPanel
		var at := dock.get_research_row().get_global_rect().get_center()
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = at
			click.global_position = at
			Input.parse_input_event(click)
			await get_tree().process_frame
		if "close" in args:
			await get_tree().create_timer(1.0).timeout
			var screen := system.find_child("ResearchScreen") as ResearchScreen
			(screen.find_child("CloseButton") as Control).mouse_entered.emit()


func _take_mechanics_call(system: SolarSystem) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	(system.find_child("Ember") as Planet).has_lab = true
	(system.find_child("ResearchGuide") as ResearchGuide).saver = null
	system.get_ledger().credits = 300
	system.get_ledger().earn_research(10)
	(system.find_child("ResourceBar") as ResourceBar).commit()
	system.find_child("MechanicCall").call(&"_debug_unlock")
	await get_tree().create_timer(1.0).timeout
	print("ringing, held: ", bus.grounded)
	var notice := (system.find_child("Notices") as NoticeStack).get_notices()[0]
	notice.action_pressed.emit()
	notice.dismiss()
	await get_tree().create_timer(3.0).timeout
	var panel := system.find_child("TransmissionPanel") as TransmissionPanel
	panel.skip()
	panel.accept()
	await panel.answered
	print("call closed, held: ", bus.grounded)
	await get_tree().create_timer(1.5).timeout
	print("points card, held: ", bus.grounded, ", paused: ", get_tree().paused)


func _show_quick_text(system: SolarSystem, args: PackedStringArray) -> void:
	var quick := system.find_child("BusQuickText") as BusQuickText
	await get_tree().process_frame
	if "quest" in args:
		_end_a_quest(system, "failed" in args)
	elif "gain" in args:
		quick.show_text("Straight to the Moon!", CHECK, BusQuickText.Kind.GAIN)
	elif "loss" in args:
		quick.show_text("Rough stop!", FUEL, BusQuickText.Kind.LOSS)
	else:
		quick.show_text("Quick stop!", TIMER)


# The quest giver takes on a quest about a passenger on board, and it ends at once.
func _end_a_quest(system: SolarSystem, failed: bool) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	var passenger := Passenger.new(COMMUTER, bus.get_docked_planet(), 60.0, 40.0)
	(system.find_child("Cabin") as Cabin).board(passenger)
	var quest := ExpressQuest.new()
	quest.passenger = passenger
	quest.goal = ExpressGoal.new(passenger)
	(system.find_child("QuestGiver") as QuestGiver).take_on(quest)
	if failed:
		quest.goal._fail()
	else:
		quest.goal._complete()


# The quest giver takes on a fly past quest about the planet named [param past], asked by a
# passenger on board.
func _take_on_a_flyby(system: SolarSystem, past: String) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	var passenger := Passenger.new(COMMUTER, system.find_child("Frost") as Planet, 60.0, 40.0)
	(system.find_child("Cabin") as Cabin).board(passenger)
	var quest := FlybyQuest.new()
	quest.passenger = passenger
	quest.planet = system.find_child(past) as Planet
	quest.reward_credits = FlybyQuest.REWARD_CREDITS[0]
	quest.reward_research = FlybyQuest.REWARD_RESEARCH[0]
	quest.accept()
	var giver := system.find_child("QuestGiver") as QuestGiver
	giver.enabled = false
	if "hint" in OS.get_cmdline_user_args():
		(system.find_child("FeatureHints") as FeatureHints).saver = null
	giver.take_on(quest)
	if "pointed" in OS.get_cmdline_user_args():
		giver.pointed = quest
	assert(bus.get_docked_planet() != quest.planet, "the bus is docked at %s" % past)


func _board_on_a_full_bus(system: SolarSystem) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	var cabin := system.find_child("Cabin") as Cabin
	for i: int in cabin.get_free_seats():
		cabin.board(Passenger.new(COMMUTER, bus.get_docked_planet(), 60.0, 40.0))
	(system.find_child("WaitingPassengers") as WaitingPassengers).add(bus.get_docked_planet())
	# Once the dock panel has slid in.
	await get_tree().create_timer(0.6).timeout
	_press(system.find_child("BoardButton", true, false) as Control)


# Moves the pointer onto [param control] and presses the left button there, without letting go.
func _press(control: Control) -> void:
	var at := get_viewport().get_final_transform() * control.get_global_rect().get_center()
	# The window's own pointer too, or its next move takes the hover, and the hold, away.
	get_viewport().warp_mouse(control.get_global_rect().get_center())
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.global_position = at
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()


# Moves the pointer onto [param planet] as the camera sees it, or with null to the top
# left corner, over nothing.
func _point_at(planet: Planet) -> void:
	var camera := get_viewport().get_camera_3d()
	var at := Vector2(4.0, 300.0)
	if planet:
		at = camera.unproject_position(planet.get_body_global_position())
	get_viewport().warp_mouse(at)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)


# A made-up person's pick-up marker over Terra, or the planet named after `PickUp`, and with
# `open` the pointer on that planet once it has grown in, with `lab` the lab badges shown,
# and with `leave` the marker taken away once it has grown in.
func _show_pick_up(system: SolarSystem, args: PackedStringArray) -> void:
	var named := args[1] if args.size() > 1 and args[1] not in ["open", "lab", "leave"] else "Terra"
	if "lab" in args:
		(system.find_child("LabBadges") as Control).show()
	var planet := system.find_child(named) as Planet
	var passenger := Passenger.new(COMMUTER, planet, 60.0, 40.0)
	var markers := system.find_child("PickUpMarkers") as PickUpMarkers
	markers.show_marker(planet, passenger, "Waiting for a pick-up")
	if "leave" in args:
		await get_tree().create_timer(0.5).timeout
		markers.remove_marker(planet)
	if "open" not in args:
		return
	await get_tree().create_timer(0.5).timeout
	# The planet moves, so the pointer follows it.
	while is_inside_tree():
		_point_at(planet)
		await get_tree().process_frame


# Three passengers ride to the planet the bus is docked at, and 1.5 s later it stops there:
# two rate the ride five stars and one three.
func _rate_five_stars(system: SolarSystem) -> void:
	var bus := system.find_child("Bus") as FrameshiftBus
	var cabin := system.find_child("Cabin") as Cabin
	await get_tree().create_timer(1.0).timeout
	var on_board: Array[Passenger] = []
	for i: int in 3:
		var passenger := Passenger.new(COMMUTER, bus.get_docked_planet(), 60.0, 40.0)
		cabin.board(passenger)
		on_board.append(passenger)
	await get_tree().create_timer(1.5).timeout
	for i: int in on_board.size():
		on_board[i].happiness = Passenger.MAX_HAPPINESS if i != 1 else 60.0
	cabin.stop_at(bus.get_docked_planet())
