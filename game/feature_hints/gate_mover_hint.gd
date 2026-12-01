extends Node
## Offers the warp gate feature hint the first time the dock panel's warp row offers to move
## the system's warp gates there ([GateMover]): as the research screen closes
## on the Relocation permit upgrade at a planet with no gate, or at the first such planet after. On
## the warp row, once the panel is all the way in and the row has shown for
## [constant SETTLE_SECONDS], so the card opens on a panel that has stopped moving.

## Seconds the move row shows in a panel that is in before the hint opens: a beat.
const SETTLE_SECONDS := 0.3

@export var hints: FeatureHints
@export var dock_panel: DockPanel
@export var mover: GateMover

# How long the move row has shown in a panel that is in.
var _shown_for := 0.0


func _ready() -> void:
	hints.set_debug_target(&"gate_mover", dock_panel.get_teleport_row)


func _process(delta: float) -> void:
	var row := dock_panel.get_teleport_row()
	var offers := not mover.get_offer(dock_panel.planet).is_empty()
	if not dock_panel.is_in() or not row.is_visible_in_tree() or not offers:
		_shown_for = 0.0
		return
	_shown_for += delta
	if _shown_for >= SETTLE_SECONDS and hints.offer(&"gate_mover", row):
		set_process(false)
