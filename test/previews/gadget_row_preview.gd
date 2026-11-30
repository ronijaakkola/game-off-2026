extends Node
## The solar system with three of Tim's Gadgets given, for capturing the heads beside the
## bus bars: the bus leaves Ember for Terra at once, so the heads sway as it speeds up.
## With "docked" after `--`, the bus stays docked and the heads stand still, the last of
## them still growing in. With "hint" as well, the gadgets' feature hint opens on the first
## head, unless the player has closed it before.


func _ready() -> void:
	var system := $SolarSystem as Node3D
	var gadgets := system.get_node(^"TimGadgets") as TimGadgets
	if "hint" in OS.get_cmdline_user_args():
		# Hints show only in a saved run, which a preview isn't.
		(system.get_node(^"FeatureHints") as FeatureHints).saver = null
	for id: StringName in Gadget.BY_LEVEL:
		gadgets.give(Gadget.make(id))
	if "docked" in OS.get_cmdline_user_args():
		return
	var bus := system.get_node(^"Bus") as FrameshiftBus
	bus.charge_time = 0.0
	bus.plot_course(RouteStop.at_planet(system.get_node(^"World/Vela/Terra") as Planet))
	bus.frameshift_held = true
