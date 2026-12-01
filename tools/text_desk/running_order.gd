extends "res://tools/text_desk/late_order.gd"
## The text desk's running order: every text the player reads, in sections in the order
## a run meets them, each with the stage that shows it as the game does. Text that comes
## at no fixed moment, such as what a passenger is doing, has its own sections after the
## moments it could first show in.
## It names where each text is, never what it says: a file and a key in it (the readers,
## gd_strings.gd and scene_strings.gd, say how a key reads). To move a moment, move its
## line here. A text this file doesn't name still shows on the desk, under
## [constant REST]: [method build] ends with every other text in the game that looks
## written for the player.
## test/tools/text_desk/running_order_test.gd fails when a key named here no longer finds
## a text, as after a constant is renamed.

const MENU := "res://ui/main_menu/main_menu.tscn"
const TITLE_CARD := "res://ui/main_menu/title_card.tscn"
const LEVEL_CARD := "res://ui/campaign/level_card.tscn"
const LEVEL_CARD_SCRIPT := "res://ui/campaign/level_card.gd"
const LOADING := "res://core/scene_flow/loading_card.gd"
const TUTORIAL_CALL := "res://game/tutorial/tutorial_call.gd"
const TUTORIAL_CARDS := "res://game/tutorial/tutorial_cards.gd"
const TUTORIAL_RIDE := "res://game/tutorial/tutorial_ride.gd"
const MECHANIC := "res://game/research/mechanic_call.gd"
const RESEARCH_GUIDE := "res://game/research/research_guide.gd"
const QUEST_ENDING := "res://game/quests/quest_ending.gd"
const VIP_CALLS := "res://game/quests/vip_calls.gd"
const NOTICE := "res://game/solar_system/notice.gd"
const NOTICES := "res://game/solar_system/notice_stack.gd"
const GATE_MOVER := "res://game/warp_gate/gate_mover.gd"
const HEAT := "res://game/solar_system/heat_warning.gd"
const HORN := "res://game/bus/bus_horn.gd"
const STATUS_PANEL := "res://game/bus/bus_status_panel"
const TREES := "res://game/research/trees/%s_tree.tres"
const HAPPINESS := "res://game/passengers/happiness_cause.gd"
const PASSENGER_TYPE := "res://game/passengers/passenger_type.gd"
const QUEST := "res://game/quests/quest.gd"
const GATE_SERVICE := "res://game/warp_gate/gate_service.gd"
const CARD := "res://game/passengers/passenger_card.gd"
const KICK_BUTTON := "res://game/passengers/kick_button.gd"

## A quest's file, what its lines are called there, who says them, and how its
## transmission asks: the key of what it asks (in the quest's file) and what the stage needs
## to show it, as whether a planet's name follows.
const QUESTS: Array[Array] = [
	["errand", ["LINES"], "passenger", "get_ask", {}],
	["errand", ["BUSINESS_LINES"], "business", "get_ask", {}],
	["express", ["LINES"], "passenger", "get_transmission", {}],
	["flyby", ["LINES"], "passenger", "get_ask", {}],
	["warp", ["LINES"], "passenger", "get_ask", {planet = false}],
	["photo_stop", ["PHOTO_LINES"], "business", "get_ask", {}],
	["rock_ride", ["LINES"], "business", "get_ask", {planet = false}],
	["sauna", ["LINES"], "business", "get_ask", {planet = false}],
	["rescue", ["LINES", "RETURNING_LINES"], "castaway", "get_ask", {}],
	[
		"hop",
		["HOP_LINES", "HOP_RETURNING_LINES"],
		"castaway",
		"get_ask",
		{planet = false, gadget = true},
	],
	[
		"window_hop",
		["WINDOW_LINES", "WINDOW_RETURNING_LINES"],
		"castaway",
		"get_ask",
		{condition = "get_condition", gadget = true},
	],
	[
		"bump",
		["BUMP_LINES", "BUMP_RETURNING_LINES"],
		"castaway",
		"ASK",
		{planet = false, gadget = true},
	],
	["vip_tour", ["TITLE_LINES", "LINES"], "vip", "get_ask#2", {wait = "2:00", stops = true}],
]
## The passenger types that ask quests, each with what they say once it is answered.
const QUEST_ASKERS: Array[String] = ["commuter", "business", "vip"]
## What a passenger is up to on board, as each type's resource lists it.
const ACTIVITY_LINES: Array[String] = [
	"idle_lines",
	"sleep_lines",
	"watch_lines",
	"stop_lines",
	"late_lines",
	"overheat_lines",
	"docked_lines",
]
const TYPES := "res://game/passengers/types/%s.tres"
const PASSENGER_TYPES: Array[String] = [
	"commuter", "business", "vip", "boss", "boss_briefcase", "boss_bowtie", "boss_dressed"
]


## The whole running order, read from the game's files.
func build() -> Array[Section]:
	_sections.clear()
	_named.clear()
	_add_start()
	_add_tutorial()
	_add_first_shift()
	_add_shift()
	_add_boss_warnings()
	_add_passengers()
	_add_hints()
	_add_quests()
	_add_research()
	_add_promotion()
	_add_ending()
	_add_menus()
	_add_names()
	_add_place_names()
	add_rest()
	return _sections


func _add_start() -> void:
	section("1. Main menu and loading")
	all(TITLE_CARD, "node:", "label", {button = false})
	all(MENU, "node:", "label", {button = true})
	all(LEVEL_CARD, "node:", "label")
	all(LEVEL_CARD_SCRIPT, "show_level", "label")
	for level: int in [1, 2, 3]:
		one(
			"Level %d's name" % level,
			"label",
			{title = ["res://shared/level_art/level_%d.tres" % level, "resource/title"]}
		)
	all(LOADING, "TIPS/", "label", {width = 360})
	one("Tip: saving", "label", {text = [LOADING, "SAVE_TIP"]}, {width = 360})
	for level: int in [1, 2, 3]:
		all(
			"res://shared/level_art/level_%d.tres" % level, "resource/tips/", "label", {width = 360}
		)
	all(LOADING, "show_", "label")


func _add_tutorial() -> void:
	section("2. Tutorial")
	call_from(
		"The Boss's first call",
		TUTORIAL_CALL,
		"boss",
		"FIRST_CALLER",
		["FIRST_TEXT"],
		"FIRST_ANSWER"
	)
	groups(TUTORIAL_CARDS, "CARDS/", "guide", {got_it = true})
	one("{stars} in the Rating card", "label", {text = [TUTORIAL_RIDE, "describe_rating"]})
	call_from(
		"The Boss's last call", TUTORIAL_CALL, "boss", "LAST_CALLER", ["LAST_TEXT"], "LAST_ANSWER"
	)


func _add_first_shift() -> void:
	section("3. First shift (Vela)")
	one("A call rings", "notice", {text = [NOTICES, "CALL_TEXT"]}, {kind = "call"})
	one("A caller the player hasn't met", "label", {text = [NOTICE, "UNKNOWN_CALLER"]})
	call_from("The Boss's welcome", FIRST_SHIFT, "boss", "CALLER", ["OPENING", "WELCOME"], "ANSWER")
	call_from(
		"The Boss's welcome, left ringing",
		FIRST_SHIFT,
		"boss",
		"CALLER",
		["UNANSWERED_OPENING", "WELCOME"],
		"ANSWER",
		{mood = "annoyed"}
	)
	hint("goals")
	one("Goal panel header", "label", {text = [GOAL_PANEL, "HEADER"]})
	for goal: String in ["delivery_count", "earn_credits", "rating"]:
		all("res://game/goals/%s_goal.gd" % goal, "get_text", "label", {width = 200})
	planets("vela")


func _add_shift() -> void:
	section("4. During a shift: panels, notices and stamps")
	all("res://game/solar_system/dock_panel.tscn", "node:", "label")
	all("res://game/solar_system/dock_panel.gd", "_show_buttons", "label", {button = true})
	all("res://game/solar_system/boarding_row.gd", "_show_along", "label")
	for key: String in ["IDLE_TEXT", "PAID_TEXT", "UNDER_ONE_TEXT"]:
		all("res://game/solar_system/fuel_button.gd", key, "label", {button = true})
	one("Boss pays", "label", {text = ["res://game/stargate/boss_pick_up.gd", "PAYS_TEXT"]})
	all("res://game/solar_system/fuel_pump.gd", "get_stop", "notice", {kind = "error"})
	all("res://game/bus/route_bar.gd", "STATE_TEXTS/", "label")
	all("res://game/bus/route_bar.gd", "_status_text", "label")
	all("res://game/bus/route_bar.gd", "_flying_text", "label")
	one("Bus full", "notice", {text = [NOTICES, "BUS_FULL"]})
	one(
		"No route",
		"notice",
		{text = ["res://game/bus/bus_status_panel.gd", "NO_ROUTE"]},
		{kind = "tutorial"}
	)
	one(
		"Low fuel",
		"notice",
		{text = ["res://game/solar_system/low_fuel_warning.gd", "TEXT"]},
		{kind = "warning"}
	)
	one(
		"Out of fuel",
		"notice",
		{text = [NOTICES, "offer_tow#1"], action = [NOTICES, "offer_tow#2"]},
		{kind = "error"}
	)
	one("Overheating", "notice", {text = [HEAT, "WARNING_TEXT"]}, {kind = "warning"})
	one("Overheated", "notice", {text = [HEAT, "OVERHEATED_TEXT"]}, {kind = "error"})
	one("Cooled down", "notice", {text = [HEAT, "COOLED_TEXT"]})
	one("Quick stop", "quick", {text = ["res://game/solar_system/solar_system.gd", "QUICK_STOP"]})
	one(
		"Knocked in the rocks",
		"quick",
		{text = ["res://game/asteroid_field/asteroid_field.gd", "ROUGH_RIDE"]},
		{kind = "loss"}
	)
	one(
		"Capsule: full tank",
		"quick",
		{text = ["res://game/capsules/capsule_field.gd", "FULL_TANK_TEXT"]},
		{kind = "gain"}
	)
	one(
		"Capsule: someone inside",
		"quick",
		{text = ["res://game/capsules/capsule_field.gd", "RESCUED_TEXT"]},
		{kind = "gain"}
	)
	one(
		"Capsule: they jump out",
		"quick",
		{text = ["res://game/capsules/capsule_field.gd", "HOPPED_TEXT"]},
		{kind = "gain"}
	)
	all("res://game/capsules/capsule_field.gd", "_collect", "label")
	one("Honk brings one", "quick", {text = [HORN, "ANSWER_TEXT"]}, {kind = "gain"})
	one("Honk brings more", "quick", {text = [HORN, "ANSWER_TEXT_MANY"]}, {kind = "gain"})
	tooltip(
		"Honk", "res://game/bus/bus_status_panel.tscn", "node:BusBar/Row/Controls/HonkKey/Tooltip"
	)
	# The shield's tooltip names it in the scene and says what it does from the script.
	for tip: String in ["SHIELD_TIP", "SHIELD_SURF_TIP"]:
		var roles := {
			title =
			[STATUS_PANEL + ".tscn", "node:BusBar/Row/Controls/ShieldKey/ShieldTooltip/title"],
			text = [STATUS_PANEL + ".gd", tip]
		}
		one("Tooltip: shield" + (", surfing" if tip.contains("SURF") else ""), "tooltip", roles)
	tooltip("Credits", "res://game/solar_system/credits_counter.tscn", "node:Tooltip")
	tooltip("Research points", "res://game/solar_system/research_counter.tscn", "node:Tooltip")
	tooltip("Rating", "res://game/solar_system/rating_counter.tscn", "node:Tooltip")
	tooltip("Menu button", "res://ui/pause_menu/pause_button.tscn", "node:Card/Button/Tooltip")
	for tip: Array in [
		["Drifting capsule", "res://game/capsules/capsule_tooltip.gd", "TEXT"],
		["Asteroid field", "res://game/asteroid_field/asteroid_field_tooltip.gd", "TEXT"],
		["Warp gate", "res://game/warp_gate/warp_gate_tooltip.gd", "TEXT"],
		["Research planet", "res://game/solar_system/lab_badges.gd", "TOOLTIP_TEXT"],
		["Remove a stop", "res://game/bus/remove_badge.gd", "TEXT"],
	]:
		one("Tooltip: %s" % tip[0], "tooltip", {title = [tip[1], tip[2]]})
	all("res://game/solar_system/waiting_markers.gd", "_show_tooltip", "tooltip", {role = "text"})
	all(GATE_SERVICE, "TEXT", "label", {button = true})
	one(
		"Tooltip: a warp gate's route",
		"tooltip",
		{title = [GATE_SERVICE, "ROUTE_TEXT"], text = [GATE_SERVICE, "COST_TEXT"]}
	)
	one(
		"Tooltip: a warp gate, short of fuel",
		"tooltip",
		{title = [GATE_SERVICE, "ROUTE_TEXT"], text = [GATE_SERVICE, "SHORT_TEXT"]}
	)
	for key: String in ["MOVE_TEXT", "COOLDOWN_TEXT"]:
		all(GATE_MOVER, key, "label", {button = true})
	for step: Array in [["Moving a gate", "REMOVE_TEXT"], ["Moving a gate, then", "PICK_TEXT"]]:
		one(
			step[0],
			"notice",
			{text = [GATE_MOVER, step[1]], action = [GATE_MOVER, "CANCEL_TEXT"]},
			{kind = "warning"}
		)
	all("res://game/bus/bus_panel.tscn", "node:", "label")
	all("res://game/bus/bus_panel.gd", "STAT_NAMES/", "label")
	all("res://game/bus/bus_panel.gd", "TRAIT_NAMES/", "label")


func _add_passengers() -> void:
	section("5. Passengers: what they are doing and how they feel (any time)")
	all("res://game/passengers/passenger_panel.tscn", "node:", "label")
	one(
		"Boarding",
		"label",
		{text = ["res://game/passengers/passenger.gd", "BOARDING_LINE"]},
		{width = 150}
	)
	all(PASSENGER_TYPE, "idle_lines/", "label", {width = 150})
	all(PASSENGER_TYPE, "docked_lines/", "label", {width = 150})
	for type: String in PASSENGER_TYPES:
		for lines: String in ACTIVITY_LINES:
			all(TYPES % type, "resource/%s/" % lines, "label", {width = 150})
	for need: String in ["snack", "drink"]:
		all("res://game/passengers/needs/%s.tres" % need, "resource/", "label", {width = 150})
	for amenity: String in ["food_dispenser", "serving_robots"]:
		all(
			"res://game/passengers/amenities/%s.tres" % amenity, "resource/", "label", {width = 150}
		)
	one(
		"Station serves them",
		"label",
		{text = ["res://game/passengers/request_serving.gd", "STATION_LINE"]},
		{width = 150}
	)
	one("Getting off", "label", {text = [CARD, "show_rating"]}, {width = 150})
	one("Five-star ride", "label", {text = [CARD, "FIVE_STAR_TEXT"]}, {width = 150})
	one(
		"Five stars, on the panel",
		"label",
		{text = ["res://game/passengers/passenger_panel.gd", "FIVE_STARS"]}
	)
	one(
		"Tooltip: kick",
		"tooltip",
		{title = [KICK_BUTTON, "KICK_TITLE"], text = [KICK_BUTTON, "KICK_TEXT"]}
	)
	one(
		"Tooltip: drop-off",
		"tooltip",
		{title = [KICK_BUTTON, "DROP_TITLE"], text = [KICK_BUTTON, "DROP_TEXT"]}
	)
	for key: String in ["NOWHERE_TEXT", "VIP_TEXT"]:
		all("res://game/passengers/destination_group.gd", key, "label")
	all(HAPPINESS, "get_ups", "label", {width = 150})
	all(HAPPINESS, "get_downs", "label", {width = 150})
	all(HAPPINESS, "EVENT_LABELS/", "label", {width = 150})
	one(
		"Bus quality",
		"label",
		{text = ["res://game/passengers/comfort.gd", "from_traits"]},
		{width = 150}
	)
	one(
		"Tooltip: docked",
		"tooltip",
		{text = ["res://game/passengers/docked_mark.gd", "TOOLTIP_TEXT"]}
	)
	one(
		"Tooltip: frustrated",
		"tooltip",
		{text = ["res://game/passengers/happiness_cap.gd", "TOOLTIP_TEXT"]}
	)
	one(
		"Tooltip: returning passenger",
		"tooltip",
		{
			title = ["res://game/passengers/passenger_photo.gd", "RETURNING_TITLE"],
			text = ["res://game/passengers/passenger_photo.gd", "RETURNING_TEXT"]
		}
	)
	for type: String in ["business", "vip"]:
		one(
			"Tooltip: %s badge" % type,
			"tooltip",
			{text = ["res://game/passengers/types/%s.tres" % type, "resource/description"]}
		)


func _add_hints() -> void:
	section("6. Feature hints, as the player meets each")
	for hint: String in [
		"requests",
		"drinks",
		"business",
		"returning",
		"quests",
		"gadgets",
		"heat_zone",
		"asteroid_field",
		"warp_drive",
		"vip",
		"gate_mover",
	]:
		hint(hint)


func _add_quests() -> void:
	section("7. Quests: passengers calling")
	for quest: Array in QUESTS:
		var path := "res://game/quests/%s_quest.gd" % quest[0]
		var options: Dictionary = quest[4]
		for lines: String in quest[1]:
			for key: String in keys(path, lines + "/"):
				var roles := {text = [path, key], quest = [path, quest[3]]}
				roles.decline = [QUEST, "get_transmission#1"]
				roles.accept = [QUEST, "get_transmission"]
				if options.has("condition"):
					roles.condition = [path, options.condition]
				var returning := "returning " if lines.contains("RETURNING") else ""
				var title := (
					"%s (%s) %s%s"
					% [str(quest[0]).capitalize(), quest[2], returning, key.get_file()]
				)
				one(title, "transmission", roles, options.merged({caller = quest[2]}))
		# What it asks on the goal panel, and its goal's lines, once for a quest listed twice.
		if quest[0] != QUESTS[(QUESTS.find(quest) + 1) % QUESTS.size()][0]:
			all(path, "get_ask", "label")
			all(path, "get_transmission", "label")
			goal("res://game/goals/%s_goal.gd" % quest[0])
	one(
		"Capsule: Major Tim's passenger bumped",
		"quick",
		{text = ["res://game/capsules/capsule_field.gd", "BUMPED_TEXT"]},
		{kind = "gain"}
	)
	_add_gadgets()
	one("VIP: unknown caller", "label", {text = [VIP_CALLS, "UNKNOWN_NAME"]})
	one("VIP: waiting marker", "tooltip", {title = [VIP_CALLS, "MARKER_LINE"]})
	hint("quests")
	one("Quest done", "quick", {text = [QUEST_ENDING, "COMPLETED_TEXT"]}, {kind = "gain"})
	one("Quest failed", "quick", {text = [QUEST_ENDING, "FAILED_TEXT"]}, {kind = "loss"})
	one("Quest done notice", "notice", {text = [QUEST_ENDING, "show_done"]})
	one("Quest failed notice", "notice", {text = [QUEST_ENDING, "show_failed"]}, {kind = "warning"})
	for type: String in QUEST_ASKERS:
		for lines: String in ["quest_declined_lines", "quest_failed_lines", "quest_done_lines"]:
			all(TYPES % type, "resource/%s/" % lines, "label", {width = 150})


func _add_research() -> void:
	section("8. Research: the mechanic and the lab")
	call_from("Rusty opens research", MECHANIC, "mechanic", "", ["RESEARCH_TEXT"], "ANSWER")
	groups(RESEARCH_GUIDE, "CARDS/", "guide", {got_it = true})
	one("{what} in the New upgrades cards", "label", {text = [RESEARCH_GUIDE, "REMIND_TEXT"]})
	all("res://game/research/research_screen.tscn", "node:", "label")
	one(
		"Locked upgrade",
		"label",
		{text = ["res://game/research/research_screen.gd", "PROMOTION_TEXT"]}
	)
	one(
		"Stage in next level",
		"label",
		{text = ["res://game/research/research_screen.gd", "NEXT_LEVEL_TEXT"]}
	)
	one(
		"Shipment countdown",
		"label",
		{text = ["res://game/research/research_screen.gd", "SHIPMENT_TEXT"]}
	)
	one(
		"Shipment, one delivery",
		"label",
		{text = ["res://game/research/research_screen.gd", "SHIPMENT_ONE_TEXT"]}
	)
	one(
		"Shipment arriving",
		"label",
		{text = ["res://game/research/research_screen.gd", "SHIPMENT_DUE_TEXT"]}
	)
	for key: String in ["LACKING_TEXT", "UNKNOWN_TEXT"]:
		all("res://game/research/upgrade_tooltip.gd", key, "label")
	for key: String in ["BUY_POINT_TEXT", "SELL_POINT_TEXT"]:
		all("res://game/research/research_screen.gd", key, "label", {button = true})
	for tree: String in ["blue", "green", "orange"]:
		upgrades(TREES % tree)
	call_from("Rusty's second shipment", MECHANIC, "mechanic", "", ["STAGE_TEXTS/0"], "ANSWER")
	call_from("Rusty's last shipment", MECHANIC, "mechanic", "", ["STAGE_TEXTS/1"], "ANSWER")
	one(
		"Rusty's last shipment in Sol",
		"transmission",
		{text = [SYSTEMS % "sol", "node:./mechanic_call"], accept = [MECHANIC, "ANSWER"]},
		{caller = "mechanic"}
	)


func _add_menus() -> void:
	section("11. Menus (any time)")
	all("res://ui/pause_menu/pause_menu.tscn", "node:", "label", {button = true})
	all("res://ui/pause_menu/pause_menu.gd", "_show_last_save", "label")
	all("res://ui/pause_menu/pause_menu.gd", "_ago", "label")
	all("res://ui/settings/settings_menu.tscn", "node:", "label")
	all("res://ui/controls/controls_screen.tscn", "node:", "label")
	all("res://ui/campaign/campaign_screen.tscn", "node:", "label")
	all("res://ui/campaign/campaign_screen.gd", "_pick", "label", {button = true})
	all("res://ui/campaign/restart_dialog.gd", "ask", "label", {width = 280})
	all("res://ui/credits/credits_screen.tscn", "node:", "label")
	all("res://ui/guide_card/guide_card.tscn", "node:Pad/Rows/Header", "label")
	all("res://ui/guide_card/guide_card.tscn", "node:Pad/Rows/Footer", "label", {button = true})


func _add_names() -> void:
	section("12. Passenger types, names and titles")
	one("The castaway", "label", {text = ["res://game/capsules/castaway.gd", "NAME"]})
	for key: String in ["from_boss", "MECHANIC_NAME", "CEO_NAME"]:
		all("res://game/transmissions/transmission.gd", key, "label")
	for type: String in PASSENGER_TYPES:
		var path := TYPES % type
		one("Type: %s" % type, "label", {text = [path, "resource/display_name"]})
		if _store.has(path, "resource/description"):
			one("Badge: %s" % type, "tooltip", {text = [path, "resource/description"]})
		all(path, "resource/titles/", "label")
		all(path, "resource/names/", "label")
