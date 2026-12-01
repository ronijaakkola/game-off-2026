class_name AsteroidField
extends Node3D
## An asteroid field: a band of rocks round the star, where [member belt] says, turning
## slowly about it as the planets do, with gaps the bus flies through freely. Flying among
## the rocks, the bus is slowed to [member rough_speed], braking into it rather than
## stopping dead, and every [member bump_seconds] a rock knocks it: everyone on board takes
## a shock of [member bump_shock] and gets over it slowly for [member shaken_seconds]
## ([method Cabin.bump], which lifts a rock lover instead), and is thrown about in their
## seat, the bus rocks and the camera shakes. Holding still among them, or towed, costs
## nothing. With the bus's [member shield] up they don't knock it, and where a knock would
## have come only [constant PARRY_SOUND] sounds, and with Asteroid surfing
## they don't slow it either, and it flies [constant BusShield.SURF_BOOST] percent faster
## among them; the field tells the shield so, which burns more fuel for it.
## Put it at the star's centre.
##
## The rocks are two MultiMeshes, big rocks and pebbles, each one draw call, built at load
## from [RockMesh] shapes, so there is nothing to model and nothing to update per frame but
## the belt's turn and the tumble's clock. They tumble in their shader, by that clock, so
## they stop with the game.
##
## It lowers [member FrameshiftBus.speed_cap] after the [HeatZone] has set it for the frame
## ([constant FrameOrder.AFTER_HEAT_ZONE]), so the lower of the two holds, and lifts it
## again as the bus leaves the rocks, so it works with no HeatZone too.

## The bus flew into the rocks.
signal entered_rocks
## A rock knocked the bus.
signal bumped

const ALERT := preload("res://shared/icons/triangle_alert.svg")
const ROUGH_RIDE := "Rough ride!"
## The lightest knock's share of the hardest one's strength.
const LIGHTEST_BUMP := 0.35
## What sounds in place of a knock while the shield is up.
const PARRY_SOUND := preload("res://game/asteroid_field/shield_parry.ogg")

## Where the rocks are and where the gaps are.
@export var belt: AsteroidBelt
## The bus it slows. None, and the field only draws.
@export var bus: FrameshiftBus
## Whose passengers the bumps shock. None shocks nobody.
@export var cabin: Cabin
## Says "Rough ride!" over the bus as it flies into the rocks. None says nothing.
@export var quick_text: BusQuickText
## Turns the belt at the planets' pace, slowing when they do. None turns it at full speed.
@export var orbit_clock: OrbitClock
## While it is up, no rock knocks the bus, though the rocks still slow it unless it surfs
## them ([method BusShield.surfs_rocks]). None, and nothing shields it.
@export var shield: BusShield
## Seconds per turn of the belt, at full speed. Negative turns it the other way. The gaps
## move with it, so the slower it turns the easier they are to hit: at 600 a gap halfway
## across the belt drifts about 0.18 units a second, a third of a unit while the bus crosses.
@export var orbit_period := 600.0
@export_group("Ride")
## The fastest the bus flies among the rocks, in units a second.
@export_range(0.05, 5.0, 0.05) var rough_speed := 0.4
## How fast the bus brakes to [member rough_speed] on flying in, in units a second, each
## second.
@export_range(0.1, 20.0, 0.1) var brake := 3.0
## Seconds between bumps among the rocks. The first comes on flying in.
@export_range(0.1, 10.0, 0.05) var bump_seconds := 0.8
## How much happiness each bump takes from everyone on board.
@export_range(-50.0, 0.0, 0.5) var bump_shock := -1.0
## Seconds of flying after a bump in which everyone it shocked climbs back slowly
## ([member Passenger.shaken]), so the shock outlasts the rocks.
@export_range(0.0, 300.0, 1.0) var shaken_seconds := 60.0
## How hard the hardest bump throws the passengers about and rocks the bus, in units a
## second, each second, from one side or the other. Each bump is a third of that or more.
@export_range(0.0, 3.5, 0.1) var bump_jolt := 3.0
## How hard each bump shakes the camera, from 0 to 1.
@export_range(0.0, 1.0, 0.01) var bump_shake := 0.15
## How far the bus may brush the rocks without hitting them: the gaps count this much wider
## and the band this much narrower, for the bus's centre.
@export_range(0.0, 1.0, 0.01) var clearance := 0.2
## How much further the bus may stray past a gap's side, among its first rocks, before they
## count: a gap flies this much wider on each side than it looks.
@export_range(0.0, 2.0, 0.01) var gap_leeway := 0.5
@export_group("Sound")
## The sounds of a knock, one picked at random for each. None is silent.
@export var bump_sounds: Array[AudioStream] = []
## How far its pitch strays at random from knock to knock (0.15 is ±15%).
@export_range(0.0, 0.5, 0.01) var bump_pitch_jitter := 0.15
## How loud the lightest knock sounds, as a share of the hardest one: in between, a harder
## knock is louder.
@export_range(0.0, 1.0, 0.05) var light_bump_volume := 0.4
## How far the shield's parry strays in pitch at random from one to the next.
@export_range(0.0, 0.5, 0.01) var parry_pitch_jitter := 0.1
@export_group("Look")
@export var rock_seed := 7
@export_range(0, 10000) var rock_count := 350
@export_range(0, 20000) var pebble_count := 300
## The widest open spot left among the rocks, outside the gaps, in units: a wider one gets
## a rock of its own, so nothing but a gap looks wide enough to fly through. 0 leaves them.
@export_range(0.0, 5.0, 0.05) var open_spot := 1.3
## How far above or below the orbit plane the rocks reach, at the band's middle.
@export_range(0.0, 2.0, 0.01) var height := 0.35
## The rocks' colour, and the tint of their night side.
@export var rock_color := Color(0.831, 0.925, 1.0)
@export var shadow_color := Color(0.541, 0.651, 0.902)

# The cap it puts on the bus's speed, easing down to rough_speed among the rocks.
var _cap := INF
var _in_rocks := false
var _until_bump := 0.0
# Seconds until the shield's next parry. It follows the knocks while the shield is down, so
# a shield raised among the rocks parries where the next knock would have come.
var _until_parry := 0.0
# Seconds of play the rocks have tumbled for, which stops while the game is paused.
var _tumble_time := 0.0
# The boost on the bus's top speed while it surfs the rocks, on the bus's stats while
# _surfing.
var _surf_boost := StatModifier.new(
	BusStats.Type.MAX_SPEED, StatModifier.Kind.PERCENT, BusShield.SURF_BOOST
)
var _surfing := false


func _ready() -> void:
	process_priority = FrameOrder.AFTER_HEAT_ZONE
	if not belt:
		belt = AsteroidBelt.new()
	# Its own copy of the scene's material, so each field has its own colours and star.
	var material := (%Rocks as MultiMeshInstance3D).material_override.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"color", rock_color)
	material.set_shader_parameter(&"shadow_color", shadow_color)
	(%Rocks as MultiMeshInstance3D).material_override = material
	(%Pebbles as MultiMeshInstance3D).material_override = material
	var rng := RandomNumberGenerator.new()
	rng.seed = rock_seed
	(%Rocks as MultiMeshInstance3D).multimesh = RockScatter.scatter(
		belt, RockMesh.build(rock_seed, 1, 0.55), rock_count, 0.12, 0.75, height, rng, open_spot
	)
	(%Pebbles as MultiMeshInstance3D).multimesh = RockScatter.scatter(
		belt, RockMesh.build(rock_seed + 1, 0, 0.4), pebble_count, 0.03, 0.09, height, rng
	)


## Draws every rock at [param value] of its size where it sits, from 0 (gone) to 1, as the
## [StarChart] does to take the field out. The rocks the bus rides through stay.
func set_rock_size(value: float) -> void:
	var material := (%Rocks as MultiMeshInstance3D).material_override as ShaderMaterial
	material.set_shader_parameter(&"size", value)


## Whether the bus is among the rocks now, flying.
func is_bus_in_rocks() -> bool:
	return _in_rocks


func _process(delta: float) -> void:
	_tumble_time += delta
	var pace := orbit_clock.get_speed() if orbit_clock else 1.0
	if orbit_period != 0.0:
		rotation.y = wrapf(rotation.y + TAU / orbit_period * pace * delta, 0.0, TAU)
	# Each on its own, so the pebbles stop tumbling too should they get their own material.
	# The star they circle lights them, wherever the field sits on the map.
	for node: Node in [%Rocks, %Pebbles]:
		var material := (node as MultiMeshInstance3D).material_override as ShaderMaterial
		ShaderValues.show(material, &"tumble", 0.0 if Settings.reduce_motion else 1.0)
		ShaderValues.show(material, &"tumble_time", _tumble_time)
		ShaderValues.show(material, &"light_source", global_position)
	if bus:
		_ride(delta)


func _ride(delta: float) -> void:
	var flying := bus.state == FrameshiftBus.State.FLYING and not bus.is_towing()
	var was_in := _in_rocks
	var at := to_local(bus.global_position)
	_in_rocks = (
		flying
		and belt.is_in_band(at, clearance)
		and not belt.is_in_gap(at, -clearance - gap_leeway)
	)
	# Before the top speed is read below, so the cap holds the boost while it surfs.
	_surf(_in_rocks and _shielded() and shield.surfs_rocks())
	if not _in_rocks:
		# Leaving, it lifts the cap it put on, unless something has set another since, as
		# a HeatZone does every frame. With none, nothing else would give the speed back.
		if was_in and bus.speed_cap == _cap:
			bus.speed_cap = INF
		_cap = INF
		return
	if not was_in:
		_cap = bus.get_stats().get_stat(BusStats.Type.MAX_SPEED).get_value()
		_until_bump = 0.0
		_until_parry = 0.0
		if quick_text and not _shielded():
			quick_text.show_text(ROUGH_RIDE, ALERT, BusQuickText.Kind.LOSS)
		entered_rocks.emit()
	var shielded := _shielded()
	if shielded:
		# The shield takes the knocks, so the next one comes as soon as it drops. The rocks
		# still slow the bus, unless it surfs them: then, should the shield drop among them,
		# the bus brakes in from top speed.
		shield.ward_off(BusShield.Ward.ROCKS)
		_until_bump = 0.0
		_parry(delta)
		if shield.surfs_rocks():
			if bus.speed_cap == _cap:
				bus.speed_cap = INF
			_cap = bus.get_stats().get_stat(BusStats.Type.MAX_SPEED).get_value()
			return
	_cap = move_toward(_cap, rough_speed, brake * delta)
	bus.speed_cap = minf(bus.speed_cap, _cap)
	if shielded:
		return
	_until_bump -= delta
	if _until_bump <= 0.0:
		_until_bump += bump_seconds
		_bump()
	_until_parry = _until_bump


# Sounds the shield's parry at the knocks' pace.
func _parry(delta: float) -> void:
	_until_parry -= delta
	if _until_parry <= 0.0:
		_until_parry += bump_seconds
		Audio.play_sfx(PARRY_SOUND, parry_pitch_jitter)


func _shielded() -> bool:
	return shield != null and shield.is_up()


# Puts the surfing boost on the bus's top speed, or with [param on] false takes it off.
func _surf(on: bool) -> void:
	if on == _surfing:
		return
	_surfing = on
	if on:
		bus.get_stats().add_modifier(_surf_boost)
	else:
		bus.get_stats().remove_modifier(_surf_boost)


func _bump() -> void:
	if cabin:
		cabin.bump(bump_shock, shaken_seconds)
	# From one side or the other, a light knock or a hard one.
	var strength := randf_range(LIGHTEST_BUMP, 1.0)
	var side := strength * (1.0 if randf() < 0.5 else -1.0)
	bus.felt_push.jolt(Vector2(side, randf_range(-0.5, 0.5)) * bump_jolt)
	bus.get_model().jolt(side * bump_jolt / FeltPush.MAX)
	var heading := bus.global_basis.z
	Feedback.shake(bump_shake, Vector2(heading.x, heading.z))
	if not bump_sounds.is_empty():
		var volume := remap(strength, LIGHTEST_BUMP, 1.0, light_bump_volume, 1.0)
		Audio.play_sfx(bump_sounds.pick_random(), bump_pitch_jitter, volume)
	bumped.emit()
