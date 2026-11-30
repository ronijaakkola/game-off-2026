class_name QuestKinds
extends RefCounted
## Every kind of [Quest], the one list a saved quest is put back from ([method make],
## [method restore_all]). A kind missing here would vanish from a continued run, so its test
## fails on any class that extends [Quest] and isn't listed.

const ALL: Array[GDScript] = [
	preload("res://game/quests/express_quest.gd"),
	preload("res://game/quests/flyby_quest.gd"),
	preload("res://game/quests/errand_quest.gd"),
	preload("res://game/quests/photo_stop_quest.gd"),
	preload("res://game/quests/warp_quest.gd"),
	preload("res://game/quests/rock_ride_quest.gd"),
	preload("res://game/quests/sauna_quest.gd"),
	preload("res://game/quests/rescue_quest.gd"),
	preload("res://game/quests/vip_tour_quest.gd"),
	preload("res://game/quests/hop_quest.gd"),
	preload("res://game/quests/window_hop_quest.gd"),
	preload("res://game/quests/bump_quest.gd"),
	preload("res://game/stargate/boss_pick_up_quest.gd"),
]


## A new quest of the kind [method Quest.get_kind] names [param kind], or null for a kind
## that isn't one.
static func make(kind: String) -> Quest:
	for script: GDScript in ALL:
		var quest := script.new() as Quest
		if quest.get_kind() == kind:
			return quest
	return null


## [param quests] for a save game, those whose passenger is among [param on_board], each
## with its passenger as their place among them.
static func save_all(quests: Array[Quest], on_board: Array[Passenger]) -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for quest: Quest in quests:
		if quest.passenger in on_board:
			var one := quest.to_save()
			one["passenger"] = on_board.find(quest.passenger)
			saved.append(one)
	return saved


## The quests [method save_all] gave, put back, each about the passenger at its place among
## [param on_board], with its planet found by name in [param planets]. One that can't be
## put back is left out.
static func restore_all(
	saved: Array, on_board: Array[Passenger], planets: Dictionary[String, Planet]
) -> Array[Quest]:
	var quests: Array[Quest] = []
	for one: Dictionary in saved:
		var index := int(one.get("passenger", -1))
		var quest := make(str(one.get("kind", "")))
		if index < 0 or index >= on_board.size() or not quest:
			continue
		if quest.restore(one, on_board[index], planets):
			quests.append(quest)
	return quests
