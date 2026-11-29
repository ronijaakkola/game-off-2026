class_name TimGadgets
extends Node
## The gadgets Major Tim has given the player in this run, in the order given: one for each
## of his quests the player completes ([member Quest.reward_gadget], from
## [member quest_giver]), never the same one twice: his quest in a star system whose gadget
## the player has pays credits and research points instead. The [GadgetRow] shows them and the
## [GadgetEffects] make them work. Kept with the run. The debug panel's button gives the
## next one the player doesn't have.

## The gadgets the player has changed: the run has something new to keep.
signal changed
## Major Tim's [param gadget] turned up on the bus, just now.
signal given(gadget: Gadget)
## The run was continued with [param gadget], given before.
signal put_back(gadget: Gadget)

## Seconds from a quest being done to its gadget turning up on the bus, so Major Tim is
## seen leaving first. The gadget is the player's, and kept with the run, from the start.
const QUEST_DELAY := 2.0
const DEBUG_TEXT := "Give a gadget"
const DEBUG_GROUP := "Gadgets"

## Whose quests pay the gadgets.
@export var quest_giver: QuestGiver

var _gadgets: Array[Gadget] = []


func _ready() -> void:
	if quest_giver:
		quest_giver.quest_added.connect(_on_quest_added)
	DebugPanel.add_button(DEBUG_TEXT, _debug_give, self, DEBUG_GROUP)


## Adds [param gadget] to the player's, unless they have it.
func give(gadget: Gadget) -> void:
	if not gadget or has(gadget.id):
		return
	_gadgets.append(gadget)
	changed.emit()
	given.emit(gadget)


## Whether the player has the gadget [param id] names.
func has(id: StringName) -> bool:
	return _gadgets.any(func(gadget: Gadget) -> bool: return gadget.id == id)


## Whether the player has the gadget of star system [param level], counted from 0 in the
## order they open.
func has_for_level(level: int) -> bool:
	var gadget := Gadget.for_level(level)
	return gadget != null and has(gadget.id)


## The gadgets the player has, first given first.
func get_gadgets() -> Array[Gadget]:
	return _gadgets


## The gadgets the player has, for a save game.
func to_save() -> Array[String]:
	var saved: Array[String] = []
	for gadget: Gadget in _gadgets:
		saved.append(String(gadget.id))
	return saved


## Puts back the gadgets [method to_save] gave.
func load_save(saved: Array) -> void:
	for id: Variant in saved:
		var gadget := Gadget.make(StringName(str(id)))
		if gadget and not has(gadget.id):
			_gadgets.append(gadget)
			put_back.emit(gadget)


func _on_quest_added(quest: Quest) -> void:
	if quest.reward_gadget:
		quest.goal.completed.connect(_on_quest_done.bind(quest.reward_gadget), CONNECT_ONE_SHOT)


# The player has [param gadget] at once, and it turns up [constant QUEST_DELAY] later.
func _on_quest_done(gadget: Gadget) -> void:
	if has(gadget.id):
		return
	_gadgets.append(gadget)
	changed.emit()
	get_tree().create_timer(QUEST_DELAY, false).timeout.connect(given.emit.bind(gadget))


func _debug_give() -> void:
	for id: StringName in Gadget.BY_LEVEL:
		if not has(id):
			give(Gadget.make(id))
			return
