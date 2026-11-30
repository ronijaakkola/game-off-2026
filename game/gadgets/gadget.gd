class_name Gadget
extends Resource
## One of Tim's Gadgets: a reward Major Tim leaves on the bus, with a name, a sentence on
## what it does and the icon its head wears. Each star system has its own, in the order
## they open ([method for_level]), and what each does is the [GadgetEffects]'.

## What a quest that pays a gadget shows as its reward, beside [constant HEAD].
const REWARD_TEXT := "Tim's Gadget"
const HEAD := preload("res://shared/tim_head.png")
const BEACON := &"beacon"
const VACUUM := &"vacuum"
const SLIPSTREAM := &"slipstream"
## The gadget of each star system, in the order they open.
const BY_LEVEL: Array[StringName] = [BEACON, VACUUM, SLIPSTREAM]

## Which gadget it is, for a save game and for what it does.
@export var id := &""
@export var title := ""
@export var description := ""
@export var icon: Texture2D


## The gadget [param id] names, or null when it names none.
static func make(id: StringName) -> Gadget:
	var gadget := Gadget.new()
	gadget.id = id
	match id:
		BEACON:
			gadget.title = "Capsule beacon"
			gadget.description = "Helps you to find even more capsules."
			gadget.icon = preload("res://game/gadgets/icons/radio.svg")
		VACUUM:
			gadget.title = "Capsule vacuum"
			gadget.description = "Capsules near the bus float toward it."
			gadget.icon = preload("res://game/gadgets/icons/magnet.svg")
		SLIPSTREAM:
			gadget.title = "Slipstream"
			gadget.description = "Collecting a capsule gives the bus a 2-second speed burst."
			gadget.icon = preload("res://game/gadgets/icons/chevrons_right.svg")
		_:
			return null
	return gadget


## The gadget Major Tim gives in star system [param level], counted from 0 in the order
## they open, or null past the last.
static func for_level(level: int) -> Gadget:
	return make(BY_LEVEL[level]) if level >= 0 and level < BY_LEVEL.size() else null
