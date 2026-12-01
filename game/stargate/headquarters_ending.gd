class_name HeadquartersEnding
extends Node
## The last choice, once the CEO's call has closed ([HeadquartersSearch]), and what it
## leads to. The [ChoicePanel] opens with the CEO and The Boss both on the line, the game
## paused: kick The Boss out and take the promotion, or frameshift away with them.
## Kicking, the HUD goes and the camera closes in on the bus with the black hole in view;
## The Boss is thrown out of the door as anyone kicked is ([KickedPassenger]), in their
## orange, and the hole pulls them in, faster and faster, until they are gone in its
## shadow. Fleeing, the bus jumps out, away from the hole, as it jumps between star
## systems ([method SystemJump.leave]). Either way the screen then fades to black, slowly,
## over [constant FADE_SECONDS], holds there, and the end screen comes ([SceneFlow],
## [EndScreen]). The choice ends the run, every level done, and the campaign's record keeps
## the ending ([method Campaign.finish]), for a run the main menu started: a scene run on
## its own leaves the save alone. Under Reduce motion the fade is the same: it moves
## nothing.

const END_SCREEN_SCENE := "res://ui/end_screen/end_screen.tscn"
const KICKED_PASSENGER := preload("res://game/passengers/kicked_passenger.tscn")
## Seconds from the CEO's call closing until the choice opens.
const ASK_SECONDS := 0.4
## What the CEO and The Boss say, the answer under each, and the line under that.
const CEO_TEXT := (
	"Well? The hole is not patient, and neither is the board. Kick the [color=#FFA500][shake "
	+ "rate=20 level=5]snail[/shake][/color] out. Get [money]promoted[/money] to a new boss."
)
const BOSS_TEXT := (
	"[shake rate=20 level=5]RESOURCE[/shake]! I heard every word of that. Please, hit the "
	+ "frameshift. [shout]NOW[/shout]! We can be something great together!"
)
const KICK_ANSWER := "Kick the boss out"
const FLEE_ANSWER := "Frameshift away"
const NOTES: Array[String] = ["Take the promotion", "Escape with the boss"]
## Seconds the camera holds on the bus before The Boss is thrown out.
const KICK_BEAT := 0.5
## Seconds The Boss drifts from the door before the hole takes hold, and how fast its pull
## speeds them up from then, in units per second squared.
const DRIFT_SECONDS := 0.6
const PULL := 1.1
## How near the hole's centre they are gone, as a share of its shadow's radius, and the
## seconds the screen then holds before it fades.
const GONE_SHARE := 0.6
const GONE_BEAT := 0.8
## Seconds the screen takes to fade to black at the end, and holds black before the end
## screen loads.
const FADE_SECONDS := 2.5
const BLACK_SECONDS := 0.8
## The black's layer: over the HUD and the jump's iris, under the scene change's own.
const FADE_LAYER := 90
## How far from the hole's centre the bus aims as it flees, in units.
const FLEE_DISTANCE := 40.0

@export var search: HeadquartersSearch
@export var choice_panel: ChoicePanel
@export var system_jump: SystemJump
@export var bus: FrameshiftBus
@export var rig: CameraRig
@export var hud: HudLayout
@export var star_map: StarMap
## Whose seat The Boss has, so they scream as themselves.
@export var cabin: Cabin
## Holds The Boss's figure once they are out.
@export var world: Node3D
## Whether the main menu started the run, so the choice ends it in the save.
@export var saver: GameSaver

# The Boss on their way into the hole, the seconds they have been out, and how fast the
# hole pulls them now.
var _figure: KickedPassenger
var _out_seconds := 0.0
var _pull_speed := 0.0


func _ready() -> void:
	search.call_closed.connect(ask)


func _process(delta: float) -> void:
	if not is_instance_valid(_figure):
		return
	_out_seconds += delta
	if _out_seconds < DRIFT_SECONDS:
		return
	var hole := star_map.headquarters
	var way := hole.global_position - _figure.global_position
	_pull_speed += PULL * delta
	_figure.global_position += way.normalized() * minf(_pull_speed * delta, way.length())
	if way.length() <= hole.star_radius * GONE_SHARE:
		_figure.queue_free()
		_figure = null
		_end(GONE_BEAT)


## Opens the choice, and plays the ending the player picks.
func ask() -> void:
	await get_tree().create_timer(ASK_SECONDS, false).timeout
	var ceo := Transmission.from_ceo()
	ceo.text = CEO_TEXT
	ceo.accept_text = KICK_ANSWER
	var boss := Transmission.from_boss(true)
	boss.outfit = BossPassenger.DRESSED_TYPE
	boss.caller_name = GoalsMetCall.CALLER
	boss.text = BOSS_TEXT
	boss.accept_text = FLEE_ANSWER
	choice_panel.open(ceo, boss, NOTES)
	var kicks: bool = await choice_panel.chosen
	Events.ending_chosen.emit(kicks)
	if saver and saver.is_saved_run():
		Campaign.finish(Campaign.Ending.KILLED if kicks else Campaign.Ending.SAVED)
	if kicks:
		_kick()
	else:
		_flee()


# The camera closes in on the bus, with the hole in view, and The Boss is thrown out.
func _kick() -> void:
	var hole := star_map.headquarters
	await hud.hide_all()
	rig.focus_rect = get_viewport().get_visible_rect()
	var reach := RouteStop.flat(hole.global_position - bus.global_position).length()
	rig.focus(bus, FrameshiftBus.RADIUS, reach)
	await get_tree().create_timer(rig.get_focus_seconds() + KICK_BEAT, false).timeout
	_figure = KICKED_PASSENGER.instantiate() as KickedPassenger
	_figure.light_source = bus.get_model().light_source
	# They don't shrink away in open space: the hole takes them.
	_figure.flight_seconds = 60.0
	world.add_child(_figure)
	_out_seconds = 0.0
	_pull_speed = 0.0
	var door := bus.global_transform * FrameshiftBus.DOOR
	var skin := Race.SKIN_COLORS[Transmission.BOSS_RACE]
	_figure.throw(door, -bus.global_basis.x.normalized(), skin, _get_boss())


# The bus jumps out, away from the hole.
func _flee() -> void:
	var hole := star_map.headquarters.global_position
	var away := RouteStop.flat(bus.global_position - hole).normalized()
	system_jump.leave(hole + away * FLEE_DISTANCE)
	await system_jump.left
	_end(0.0)


# [param beat] seconds from now the screen fades slowly to black and holds there, and the
# end screen comes.
func _end(beat: float) -> void:
	if beat > 0.0:
		await get_tree().create_timer(beat, false).timeout
	var layer := CanvasLayer.new()
	layer.layer = FADE_LAYER
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	add_child(layer)
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(black, ^"modulate:a", 1.0, FADE_SECONDS)
	fade.tween_interval(BLACK_SECONDS)
	await fade.finished
	SceneFlow.go_to(END_SCREEN_SCENE)


# The Boss as they ride, or as they would be had they never boarded.
func _get_boss() -> Passenger:
	for passenger: Passenger in cabin.get_passengers():
		if BossPassenger.is_boss(passenger):
			return passenger
	return BossPassenger.create(star_map.headquarters.home)
