extends "res://tools/text_desk/order_builder.gd"
## The end of the text desk's running order: the promotion and the next star systems, then
## The Boss on board, the stargate, the HQ and the ending; and the parts of earlier sections
## that came later: The Boss's warnings, Major Tim's gadgets, the star chart and the star
## and planet names. running_order.gd is the rest of the order, and builds it all.

const FIRST_SHIFT := "res://game/goals/first_shift_call.gd"
const GOAL_PANEL := "res://game/goals/goal_panel.gd"
const GOALS_MET := "res://game/goals/goals_met_call.gd"
const PROGRESSION := "res://game/solar_system/progression.gd"
const BOSS_PICK_UP_QUEST := "res://game/stargate/boss_pick_up_quest.gd"
const BOSS_PICK_UP := "res://game/stargate/boss_pick_up.gd"
const BOSS_REMARKS := "res://game/stargate/boss_remarks.gd"
const HQ_TRIP := "res://game/stargate/headquarters_trip.gd"
const HQ_SEARCH := "res://game/stargate/headquarters_search.gd"
const HQ_ENDING := "res://game/stargate/headquarters_ending.gd"
const END_SCREEN := "res://ui/end_screen/end_screen.gd"
const BOSS_WARNING := "res://game/goals/boss_warning.gd"
const STAR_CARD := "res://game/solar_system/star_card.gd"
const GADGET := "res://game/gadgets/gadget.gd"
const SYSTEM_NAMES: Array[String] = ["vela", "lyra", "sol", "horizon"]


# The Boss calling about a low rating or debt: a warning, answered or left ringing, then the
# firing, and the notice once it is put right.
func _add_boss_warnings() -> void:
	for reason: String in ["RATING", "CREDITS"]:
		var said := "WARNINGS/Reason.%s" % reason
		for ringing: bool in [false, true]:
			var roles := {caller = [GOALS_MET, "CALLER"]}
			if ringing:
				roles.opening = [BOSS_WARNING, "UNANSWERED_OPENING"]
			roles.text = [BOSS_WARNING, said]
			roles.accept = [BOSS_WARNING, "WARNING_ANSWER"]
			one(
				"The Boss warns: %s%s" % [reason.to_lower(), ", left ringing" if ringing else ""],
				"transmission",
				roles,
				{caller = "boss", mood = "furious"}
			)
		one(
			"The Boss fires you: %s" % reason.to_lower(),
			"transmission",
			{
				caller = [GOALS_MET, "CALLER"],
				text = [BOSS_WARNING, "FIRINGS/Reason.%s" % reason],
				reason = [BOSS_WARNING, "FIRED_REASONS/Reason.%s" % reason],
				decline = [BOSS_WARNING, "MAIN_MENU_ANSWER"],
				accept = [BOSS_WARNING, "RESTART_ANSWER"]
			},
			{caller = "boss", mood = "furious"}
		)
	one("The Boss is off your back", "notice", {text = [BOSS_WARNING, "RECOVERED"]})


# Major Tim's gadgets: what a hop quest offers, and each gadget's card on its bobble head.
func _add_gadgets() -> void:
	one(
		"Gadget reward, on the call",
		"label",
		{
			text =
			[
				"res://game/transmissions/transmission_panel.tscn",
				"node:Root/Center/Modal/Row/Call/Answer/Reward/GadgetReward/GadgetLabel/text"
			]
		}
	)
	one("Gadget reward, on the quest row", "label", {text = [GADGET, "REWARD_TEXT"]})
	for key: String in ["make", "make#3", "make#6"]:
		var description := "make#%d" % (int(key.get_slice("#", 1)) + 1)
		one(
			"Gadget: " + _store.read(GADGET, key),
			"tooltip",
			{
				title = [GADGET, key],
				text = [GADGET, description],
				source = ["res://game/gadgets/gadget_head.gd", "SOURCE_TEXT"]
			}
		)


# The star chart: a star's card and the chart's Close button.
func _add_star_chart() -> void:
	for key: String in ["JUMP_TEXT", "FAR_TEXT", "BACK_TEXT"]:
		all(STAR_CARD, key, "label", {button = true})
	all(STAR_CARD, "show_star", "label")
	tooltip(
		"Close star chart",
		"res://game/stargate/chart_close_button.tscn",
		"node:Card/Button/Tooltip"
	)


# Each star system's name, and its planets' and moons'.
func _add_place_names() -> void:
	for system: String in SYSTEM_NAMES:
		for key: String in keys(SYSTEMS % system, "node:"):
			if key.get_file() == "display_name":
				all(SYSTEMS % system, key, "label")


func _add_promotion() -> void:
	section("9. Promotion and the next star systems")
	one(
		"The Boss's promotion",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			opening = [GOALS_MET, "TEXT"],
			text = [GOALS_MET, "OFFER"],
			decline = [GOALS_MET, "STAY_ANSWER"],
			accept = [GOALS_MET, "JUMP_ANSWER"]
		},
		{caller = "boss"}
	)
	one(
		"The Boss's promotion, left ringing",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			opening = [GOALS_MET, "UNANSWERED_TEXT"],
			text = [GOALS_MET, "OFFER"],
			decline = [GOALS_MET, "STAY_ANSWER"],
			accept = [GOALS_MET, "JUMP_ANSWER"]
		},
		{caller = "boss", mood = "annoyed"}
	)
	one("Promoted", "label", {text = [GOAL_PANEL, "PROMOTED_HEADER"]})
	one("Jump card", "label", {text = ["res://game/goals/jump_card.gd", "LEVEL"]}, {button = true})
	hint("jump")
	one(
		"Lyra: the Boss on arrival",
		"transmission",
		{
			caller = [FIRST_SHIFT, "CALLER"],
			text = [SYSTEMS % "lyra", "node:./arrival_call"],
			accept = [SYSTEMS % "lyra", "node:./arrival_answer"]
		},
		{caller = "boss"}
	)
	planets("lyra")
	for ringing: bool in [false, true]:
		var roles := {
			caller = [GOALS_MET, "CALLER"],
			text = [SYSTEMS % "lyra", "node:./promotion_call"],
			decline = [GOALS_MET, "STAY_ANSWER"],
			accept = [GOALS_MET, "JUMP_ANSWER"]
		}
		if ringing:
			roles = {opening = [GOALS_MET, "UNANSWERED_TEXT"]}.merged(roles)
		one(
			"Lyra: the Boss's promotion" + (", left ringing" if ringing else ""),
			"transmission",
			roles,
			{caller = "boss", mood = "annoyed" if ringing else ""}
		)
	one(
		"Sol: the Boss on arrival",
		"transmission",
		{
			caller = [FIRST_SHIFT, "CALLER"],
			text = [SYSTEMS % "sol", "node:./arrival_call"],
			accept = [SYSTEMS % "sol", "node:./arrival_answer"]
		},
		{caller = "boss"}
	)
	planets("sol")
	all(
		"res://game/solar_system/dock_panel.tscn",
		"node:Card/Clip/Content/AbandonedMessage",
		"label"
	)
	one(
		"The Boss joins every system",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			opening = [GOALS_MET, "TEXT"],
			text = [GOALS_MET, "JOIN_OFFER"],
			accept = [GOALS_MET, "JOIN_ANSWER"]
		},
		{caller = "boss"}
	)
	one("Every system joined", "notice", {text = [PROGRESSION, "JOINED"]})
	_add_star_chart()


func _add_ending() -> void:
	section("10. The Boss on board, the stargate and the HQ")
	for ringing: bool in [false, true]:
		var roles := {caller = [GOALS_MET, "CALLER"], text = [BOSS_PICK_UP, "CALL_TEXT"]}
		if ringing:
			roles.opening = [GOALS_MET, "UNANSWERED_TEXT"]
		roles.accept = [GOALS_MET, "JOIN_ANSWER"]
		one(
			"Sol: the Boss's pick-up call" + (", left ringing" if ringing else ""),
			"transmission",
			roles,
			{caller = "boss", mood = "annoyed" if ringing else ""}
		)
	for key: String in ["get_ask", "arrive"]:
		one(
			_store.read(BOSS_PICK_UP_QUEST, key),
			"label",
			{text = [BOSS_PICK_UP_QUEST, key]},
			{width = 200}
		)
	one("Boss: waiting marker", "tooltip", {title = [BOSS_PICK_UP, "MARKER_LINE"]})
	one(
		"Briefcase and bowtie: waiting marker",
		"tooltip",
		{title = ["res://game/stargate/fetch_markers.gd", "LINE"]}
	)
	one("The Boss on board", "label", {text = ["res://game/passengers/boss_passenger.gd", "NAME"]})
	one(
		"The Boss boards",
		"label",
		{text = ["res://game/passengers/boss_passenger.gd", "BOARDING_LINE"]},
		{width = 150}
	)
	_boss_says("The Boss: we finally meet", "MEETING_TEXT", "MEETING_ANSWER", "MEETING_OPENING")
	_boss_says("The Boss: the stargate", "STARGATE_TEXT", "STARGATE_ANSWER")
	one(
		"The Boss: the errands",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			text = [BOSS_PICK_UP, "ERRANDS_TEXT"],
			accept = [BOSS_PICK_UP, "ERRANDS_ANSWER"]
		},
		{caller = "boss_revealed"}
	)
	one("Errands header", "label", {text = [BOSS_PICK_UP, "ERRANDS_HEADER"]})
	goal("res://game/goals/fetch_goal.gd")
	groups(BOSS_PICK_UP, "CARDS/", "guide", {got_it = true})
	for key: String in [
		"BRIEFCASE_LINE",
		"BOWTIE_LINE",
		"LYRA_LINE",
		"VELA_LINE",
		"SOL_LINE",
		"STOP_LINE",
		"TOW_LINE",
		"HONK_LINE",
		"WARP_LINE",
		"HOT_LINE",
		"IDLE_LINE",
		"KICK_LINE",
		"NEAR_HQ_LINE",
	]:
		one("The Boss from their seat: " + key, "notice", {text = [BOSS_REMARKS, key]})
	all("res://game/stargate/stargate_row.tscn", "node:", "label", {button = true})
	one(
		"The Boss: ready for the HQ",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			text = [HQ_TRIP, "CALL_TEXT"],
			accept = [HQ_TRIP, "CALL_ANSWER"]
		},
		{caller = "boss_revealed"}
	)
	one("Goal: travel to the HQ", "label", {text = [HQ_TRIP, "GOAL_TEXT"]}, {width = 200})
	one(
		"The Boss: find the HQ",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			text = [HQ_SEARCH, "BOSS_TEXT"],
			accept = [HQ_SEARCH, "BOSS_ANSWER"]
		},
		{caller = "boss_revealed"}
	)
	one("Goal: find the HQ", "label", {text = [HQ_SEARCH, "GOAL_TEXT"]}, {width = 200})
	planets("horizon")
	one(
		"The CEO: we have been expecting you",
		"transmission",
		{text = [HQ_SEARCH, "CEO_OPENING"], accept = [HQ_SEARCH, "CEO_OPENING_ANSWER"]},
		{caller = "ceo"}
	)
	for part: String in ["CEO_OFFER", "CEO_PRICE"]:
		one(
			"The CEO: %s" % part.trim_prefix("CEO_").to_lower(),
			"transmission",
			{text = [HQ_SEARCH, part], accept = [HQ_SEARCH, part + "_ANSWER"]},
			{caller = "ceo"}
		)
	one(
		"The last choice: the CEO",
		"transmission",
		{text = [HQ_ENDING, "CEO_TEXT"], accept = [HQ_ENDING, "KICK_ANSWER"]},
		{caller = "ceo"}
	)
	one(
		"The last choice: the Boss",
		"transmission",
		{
			caller = [GOALS_MET, "CALLER"],
			text = [HQ_ENDING, "BOSS_TEXT"],
			accept = [HQ_ENDING, "FLEE_ANSWER"]
		},
		{caller = "boss_revealed"}
	)
	all(HQ_ENDING, "NOTES/", "label")
	all("res://game/transmissions/choice_panel.tscn", "node:", "label")
	for ending: String in ["KILLED", "SAVED"]:
		one(
			"Ending: %s" % ending.to_lower(),
			"label",
			{
				title = [END_SCREEN, "HEADLINES/Campaign.Ending.%s" % ending],
				text = [END_SCREEN, "EPILOGUES/Campaign.Ending.%s" % ending]
			},
			{width = 520}
		)
	all(END_SCREEN, "CHOICES_HEADING", "label")
	all(END_SCREEN, "STATS_HEADINGS/", "label")
	all(END_SCREEN, "_show_choices", "label")
	all(END_SCREEN, "_hand_over", "label", {button = true})
	all("res://ui/end_screen/end_screen.tscn", "node:", "label")


# The Boss, met at last, saying [param text] in [constant BOSS_PICK_UP], with the player's
# [param answer].
func _boss_says(title: String, text: String, answer: String, opening := "") -> void:
	var roles := {caller = [GOALS_MET, "CALLER"]}
	if opening != "":
		roles.opening = [BOSS_PICK_UP, opening]
	roles.text = [BOSS_PICK_UP, text]
	roles.accept = [BOSS_PICK_UP, answer]
	one(title, "transmission", roles, {caller = "boss_revealed"})
