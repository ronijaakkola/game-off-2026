extends Node
## Offers the gadgets feature hint the first time Major Tim gives a gadget: on its head
## beside the bus bars, [constant SETTLE_SECONDS] after it is given, so the card opens on a
## head that has grown in. A hint that can't show yet, as with the bars away, is offered
## again every frame until it shows.

## Seconds from a gadget being given to the hint: time for its head to grow in, and a beat.
const SETTLE_SECONDS := GadgetHead.APPEAR_SECONDS + 0.3

@export var hints: FeatureHints
@export var gadgets: TimGadgets
@export var row: GadgetRow

# Seconds until the hint is offered.
var _until_hint := 0.0


func _ready() -> void:
	set_process(false)
	gadgets.given.connect(_on_given)
	hints.set_debug_target(&"gadgets", _first_head)


func _process(delta: float) -> void:
	_until_hint -= delta
	if _until_hint > 0.0:
		return
	if hints.has_taught(&"gadgets") or hints.offer(&"gadgets", _first_head()):
		set_process(false)


func _on_given(_gadget: Gadget) -> void:
	_until_hint = SETTLE_SECONDS
	set_process(true)


# The first gadget's head, or null with none.
func _first_head() -> Control:
	var heads := row.get_heads()
	return heads[0] if not heads.is_empty() else null
