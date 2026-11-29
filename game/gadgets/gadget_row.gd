class_name GadgetRow
extends HBoxContainer
## Tim's Gadgets on the bottom edge of the screen: a [GadgetHead] for each gadget in
## [member gadgets], standing right of the bus bars ([member beside]), with no panel under
## them, first given at the left. One given just now grows in ([method GadgetHead.appear]).
## It stays with the bars: it shows, fades and sinks as they do. Every frame it gives
## each head the push felt on [member bus], so they sway as the passengers do when the bus
## speeds up, brakes and turns.

const HEAD := preload("res://game/gadgets/gadget_head.tscn")
## Pixels between the bars' right edge and the first head.
const GAP := 8.0

## Whose gadgets it shows.
@export var gadgets: TimGadgets
## The bus whose pushes sway the heads. Without one they stand still.
@export var bus: FrameshiftBus
## The bus bars it stands beside. Without them it stays where its scene puts it.
@export var beside: Control


func _ready() -> void:
	if not gadgets:
		return
	for gadget: Gadget in gadgets.get_gadgets():
		_add(gadget, false)
	gadgets.given.connect(_add.bind(true))
	gadgets.put_back.connect(_add.bind(false))


func _process(delta: float) -> void:
	if beside:
		visible = beside.visible
		modulate.a = beside.modulate.a
		size = get_combined_minimum_size()
		var bars := beside.get_global_rect()
		global_position = Vector2(bars.end.x + GAP, bars.end.y - size.y)
	var push := bus.get_felt_acceleration() if bus else Vector2.ZERO
	for head: GadgetHead in get_heads():
		head.sway(push, delta)


## The heads it shows, first given first.
func get_heads() -> Array[GadgetHead]:
	var heads: Array[GadgetHead] = []
	heads.assign(get_children())
	return heads


func _add(gadget: Gadget, fresh: bool) -> void:
	var head := HEAD.instantiate() as GadgetHead
	head.gadget = gadget
	add_child(head)
	if fresh:
		head.appear()
