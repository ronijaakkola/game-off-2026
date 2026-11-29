class_name GateMover
extends Node
## Moves a star system's pair of warp gates ([WarpGate]) once the bus has the Warp gate
## upgrade ([constant BusTraits.Type.GATE_MOVER]). Docked at a planet with no gate in a
## system with a pair, the station's warp row ([GateService]) offers to move it there.
## Pressed ([method pick_from]), the player picks the other end on the map: every other
## planet in the system can take it, a ghost gate floating beside those with no gate, the
## way there shows as the pointer rests on one, and the notice warns that the pair where it
## stands now will be removed. A click on one, its ghost or its gate moves the pair there for
## [constant CREDITS] credits: each gate shrinks away where it stood and grows in at its new
## planet, and a gate already at the picked planet stays. A right click anywhere else, the
## notice's Cancel or the bus leaving calls it off; a left click elsewhere still drags the
## camera. After a move, the next waits [constant COOLDOWN_SECONDS] of play, the row
## counting down. Since a gate moves only to a planet with none, the bus has also docked at
## another planet since. Where each pair the player moved stands, and the wait, are kept
## with the run ([method to_save]).

## A pair was moved.
signal changed

## What moving a pair costs, in credits.
const CREDITS := 1500
## Seconds of play after a move before the next.
const COOLDOWN_SECONDS := 120.0
const MOVE_TEXT := "Move warp gate here (%d credits)"
const COOLDOWN_TEXT := "Warp gate can move again in %d:%02d"
const SHORT_TEXT := "Not enough credits (%d)"
## What the notice says while the player picks the other end: the first line, then the
## second.
const REMOVE_TEXT := "The warp gate between %s and %s will be removed."
const PICK_TEXT := "Click a planet for the gate's other end."
const CANCEL_TEXT := "Cancel"
## How far round from the side away from the star a gate floats beside a planet whose
## stargate floats there ([member WarpGate.side_degrees]).
const STARGATE_SIDE_DEGREES := 90.0

@export var bus: FrameshiftBus
## Shows what to do while the player picks the other end.
@export var notices: NoticeStack
## Shows the way to the planet under the pointer while the player picks.
@export var trip_arc: TripArc
## Whose ledger pays for the move: the player's credits.
@export var research_lab: ResearchLab
## Nothing is picked while a jump or a warp is under way.
@export var system_jump: SystemJump

# The ends of each pair the player moved, by its star system's name, to keep with the run.
var _moved: Dictionary[String, Array] = {}
# Seconds of play left before the next move.
var _cooldown := 0.0
# The planet the player picks the other end from, or null while nobody picks.
var _from: Planet
# The planets that can take the other end, while the player picks.
var _targets: Array[Planet] = []
# The ghost beside each of those with no gate.
var _ghosts: Dictionary[Planet, WarpGate] = {}
var _notice: Notice
# The planet whose way shows, as last sent to the trip arc.
var _pointed: Planet


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not _from:
		return
	if (
		bus.state != FrameshiftBus.State.DOCKED
		or bus.get_docked_planet() != _from
		or bus.route_locked
		or system_jump.is_jumping()
	):
		cancel()
		return
	var viewport := get_viewport()
	var pointed: Planet = null
	if not viewport.gui_get_hovered_control():
		pointed = _target_at(viewport.get_mouse_position())
	if pointed == _pointed:
		return
	_pointed = pointed
	if pointed:
		trip_arc.show_gate(_from, pointed)
	else:
		trip_arc.hide_trip()


# Before the solar system and the gates see the press, so picking never sets a course.
func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not _from or not click or not click.pressed:
		return
	if click.button_index != MOUSE_BUTTON_LEFT and click.button_index != MOUSE_BUTTON_RIGHT:
		return
	var target := _target_at(click.position)
	if target:
		get_viewport().set_input_as_handled()
		_move_pair(_from, target)
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		cancel()


## What the warp row offers at [param at], a planet with no gate: empty without the upgrade
## or where the system has no pair, else to move the pair there at the price, how long
## until the next move, or that the player is short of the price.
func get_offer(at: Planet) -> String:
	if not _has_trait() or not at or not at.star_system or WarpGate.of(at):
		return ""
	if _get_pair(at.star_system).size() != 2:
		return ""
	if _cooldown > 0.0:
		var seconds := ceili(_cooldown)
		return COOLDOWN_TEXT % [seconds / 60, seconds % 60]
	return (MOVE_TEXT if _can_pay() else SHORT_TEXT) % CREDITS


## Whether the warp row at [param at] offers a move the player is short of the credits for.
func is_short(at: Planet) -> bool:
	return not get_offer(at).is_empty() and _cooldown <= 0.0 and not _can_pay()


## Whether the player can start picking the other end from [param at] now: the pair can move
## there, the wait is over and they can pay.
func can_move(at: Planet) -> bool:
	return not get_offer(at).is_empty() and _cooldown <= 0.0 and _can_pay()


## Starts the player picking the other end from [param at], the planet the bus is docked at.
func pick_from(at: Planet) -> void:
	if _from or not can_move(at):
		return
	_from = at
	_targets = _get_targets(at)
	for planet: Planet in _targets:
		if not WarpGate.of(planet):
			_ghosts[planet] = _add_ghost(planet)
	var pair := _get_pair(at.star_system)
	var ends := [pair[0].planet.display_name, pair[1].planet.display_name]
	var text := REMOVE_TEXT % ends + " " + PICK_TEXT
	_notice = notices.push(text, Notice.Kind.WARNING, false, 0.0, CANCEL_TEXT)
	_notice.action_pressed.connect(cancel)


## Whether the player is picking the other end.
func is_picking() -> bool:
	return _from != null


## Calls the pick off, with nothing moved.
func cancel() -> void:
	if not _from:
		return
	_from = null
	_targets.clear()
	for ghost: WarpGate in _ghosts.values():
		ghost.queue_free()
	_ghosts.clear()
	if _pointed:
		trip_arc.hide_trip()
	_pointed = null
	if is_instance_valid(_notice) and not _notice.is_leaving():
		_notice.dismiss()
	_notice = null


## Where each pair the player moved stands and the wait left as the run last saves, to keep
## with the run.
func to_save() -> Dictionary:
	if _moved.is_empty():
		return {}
	return {"pairs": _moved.values(), "cooldown": _cooldown}


## Puts back the pairs [method to_save] kept, with no animation, finding the planets in
## [param by_name].
func load_save(saved: Dictionary, by_name: Dictionary[String, Planet]) -> void:
	for pair: Variant in saved.get("pairs", []):
		var names := pair as Array
		if names == null or names.size() != 2:
			continue
		var from: Planet = by_name.get(str(names[0]))
		var to: Planet = by_name.get(str(names[1]))
		if from and to and from != to and from.star_system and from.star_system == to.star_system:
			_place(from, to, false)
	_cooldown = clampf(float(saved.get("cooldown", 0.0)), 0.0, COOLDOWN_SECONDS)


func _move_pair(from: Planet, to: Planet) -> void:
	if not _can_pay():
		cancel()
		return
	research_lab.ledger.spend(CREDITS)
	cancel()
	_place(from, to, true)
	_cooldown = COOLDOWN_SECONDS
	changed.emit()


# Moves the pair of [param from]'s star system to stand beside [param from] and [param to].
# A gate already beside either stays. A system without a pair keeps none.
func _place(from: Planet, to: Planet, animate: bool) -> void:
	var system := from.star_system
	var pair := _get_pair(system)
	if pair.size() != 2:
		return
	# The gate already beside the planet picked stays there.
	if pair[0].planet == to or pair[1].planet == from:
		pair.reverse()
	_move(pair[0], from, animate)
	_move(pair[1], to, animate)
	_moved[String(system.name)] = [String(from.name), String(to.name)]


# Moves [param gate] to float beside [param planet]: it shrinks away where it stood and grows
# in there. Already there, it stays.
func _move(gate: WarpGate, planet: Planet, animate: bool) -> void:
	if gate.planet == planet:
		return
	if animate:
		var left := WarpGate.new()
		left.planet = gate.planet
		left.side_degrees = gate.side_degrees
		gate.get_parent().add_child(left)
		left.vanish()
	gate.planet = planet
	gate.side_degrees = _get_side(planet)
	if animate:
		gate.appear()


# A ghost of a gate beside [param planet], in its star system so it shows and hides with it.
func _add_ghost(planet: Planet) -> WarpGate:
	var ghost := WarpGate.new()
	ghost.planet = planet
	ghost.ghost = true
	ghost.side_degrees = _get_side(planet)
	planet.star_system.add_child(ghost)
	return ghost


# The warp gates beside [param system]'s planets: its pair, or none.
func _get_pair(system: StarSystem) -> Array[WarpGate]:
	var pair: Array[WarpGate] = []
	for node: Node in get_tree().get_nodes_in_group(WarpGate.GROUP):
		var gate := node as WarpGate
		if gate.planet and gate.planet.star_system == system:
			pair.append(gate)
	return pair


# The planets in [param from]'s star system that can take the other end: all but it.
func _get_targets(from: Planet) -> Array[Planet]:
	var targets: Array[Planet] = []
	for planet: Planet in from.star_system.get_planets():
		if planet != from:
			targets.append(planet)
	return targets


# The planet under [param pointer] that can take the other end, or whose ghost or gate is
# under it, or null.
func _target_at(pointer: Vector2) -> Planet:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return null
	var planet := ScreenPick.planet_at(camera, _targets, pointer)
	if planet:
		return planet
	for target: Planet in _targets:
		var marker: WarpGate = _ghosts.get(target, WarpGate.of(target))
		if marker and marker.is_visible_in_tree() and marker.covers(camera, pointer):
			return target
	return null


# How far round a gate beside [param planet] floats: clear of its stargate, if it has one.
func _get_side(planet: Planet) -> float:
	for node: Node in get_tree().get_nodes_in_group(Stargate.GROUP):
		if (node as Stargate).planet == planet:
			return STARGATE_SIDE_DEGREES
	return 0.0


func _has_trait() -> bool:
	return bus.get_stats().get_traits().has(BusTraits.Type.GATE_MOVER)


func _can_pay() -> bool:
	var ledger := research_lab.ledger
	return ledger != null and ledger.credits >= CREDITS
