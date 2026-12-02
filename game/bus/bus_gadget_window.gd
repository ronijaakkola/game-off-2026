class_name BusGadgetWindow
## When the bus's own gadgets, the shield ([BusShield]) and the horn ([BusHorn]), may work:
## not through a jump, nor with the star chart open, nor at the headquarters. Each gadget
## asks here rather than leave it to the key or the hotkey that offers it, since a key that
## has faded out with the HUD still hears its hotkey.


## Whether a gadget may work now. A null [param system_jump], [param star_chart] or
## [param star_map] never stops it, for a scene that has none.
static func is_open(system_jump: SystemJump, star_chart: StarChart, star_map: StarMap) -> bool:
	if system_jump and system_jump.is_jumping():
		return false
	if star_chart and star_chart.is_open():
		return false
	return not (star_map and star_map.is_at_headquarters())
