class_name GadgetHead
extends Control
## One of Tim's Gadgets on the screen's edge: Major Tim's head on a spring, wearing a
## badge with the gadget's icon. The head sways as a passenger's does: [method sway] gives
## it the push felt on the bus, which holds it at a lean on a spring, and when the push
## stops it swings back past upright and settles. A push to the side tips it over its
## foot, and a push forward presses it down on its spring. Each head's spring and how far
## it gives are a little its own, and a push shakes each one a little at random, so no two
## move alike. The pointer arriving flicks it.
## The pointer resting on it opens a card with the gadget's name, what it does and who it
## is from; the card belongs to the head's place, which holds still, not to the head.
## Given just now, it grows onto the dashboard from its base ([method appear]).
## Under Reduce motion the head holds still, and only fades in.

## What the card's last line says, in the faint text colour.
const SOURCE_TEXT := "A reward from Major Tim"
const SOURCE_COLOR := Color(0.957, 0.945, 1.0, 0.4)
const SOURCE_FONT_SIZE := 12
## The badge's size and the gap between its rim and its icon, in pixels: whole numbers
## that leave the icon an even size, so it sits on whole pixels in the disc's middle.
const BADGE_SIZE := 14.0
const BADGE_PAD := 2.0
## Where the spring stands, and where it meets the head while upright, in pixels.
const FOOT := Vector2(13.0, 30.0)
const NECK := Vector2(13.0, 23.0)
## The spring's coils, how far each reaches to the side in pixels, and its colour.
const COILS := 4
const COIL_REACH := 3.0
const SPRING_COLOR := Color(0.957, 0.945, 1.0, 0.65)
const SPRING_WIDTH := 1.5
## The base under the spring, as a badge's disc: dark with a faint light rim.
const BASE := Rect2(7.0, 30.0, 12.0, 3.0)
## Radians the head tips for each unit of push to the side, and pixels it sinks for each
## unit of push forward.
const TILT_GAIN := 0.1
const SINK_GAIN := 0.9
## The spring: how hard it pulls the head back to where the push holds it, and how fast
## the swing dies down. Looser than a passenger's lean, so it wobbles on.
const STIFFNESS := 70.0
const DAMPING := 3.2
## Each head's spring differs by up to this share either way, and so does how far a push
## tips it and how far it sinks, so a row never sways as one.
const SPREAD := 0.18
## How hard each head is shaken at random while pushed, for each unit of push: radians and
## pixels per second squared. Small, so two heads only drift a little apart.
const SHAKE := Vector2(1.2, 10.0)
## The most it tips, in radians, and sinks or rises, in pixels.
const TILT_MAX := 0.55
const SINK_MAX := 4.0
## How fast the pointer arriving sets it tipping, in radians per second.
const FLICK := 5.0
## The longest step the spring takes at once, in seconds, so a slow frame can't throw it.
const STEP_MAX := 1.0 / 30.0
## Appearing: how small it starts, the seconds it takes to grow, past its size and back,
## and to fade in, and how hard landing sets the head wobbling, in radians and pixels per
## second.
const APPEAR_SCALE := 0.4
const APPEAR_SECONDS := 0.45
const APPEAR_FADE_SECONDS := 0.15
const APPEAR_KICK := Vector2(4.0, 25.0)

## The gadget it stands for.
var gadget: Gadget:
	set(value):
		gadget = value
		if is_node_ready():
			_show()

# How far it leans: x the tip in radians, toward the screen's right, and y pixels down.
var _lean := Vector2.ZERO
var _velocity := Vector2.ZERO
var _stiffness := STIFFNESS
var _damping := DAMPING
# This head's own share of TILT_GAIN and SINK_GAIN.
var _gain := Vector2.ONE
var _appear: Tween


func _ready() -> void:
	_stiffness *= 1.0 + randf_range(-SPREAD, SPREAD)
	_damping *= 1.0 + randf_range(-SPREAD, SPREAD)
	_gain = Vector2(1.0 + randf_range(-SPREAD, SPREAD), 1.0 + randf_range(-SPREAD, SPREAD))
	(%Head as Control).pivot_offset = FOOT
	(%Stand as Control).pivot_offset = Vector2(FOOT.x, BASE.end.y)
	(%Stand as Control).draw.connect(_draw_stand)
	var source := Label.new()
	source.text = SOURCE_TEXT
	source.add_theme_color_override(&"font_color", SOURCE_COLOR)
	source.add_theme_font_size_override(&"font_size", SOURCE_FONT_SIZE)
	(%Tooltip as Tooltip).extra = source
	mouse_entered.connect(_on_mouse_entered)
	_show()


## Sways the head with [param push], the push felt on the bus in units per second squared
## (+x toward the bus's right, +y forward), [param delta] seconds after last time. It
## faces the player as a passenger's portrait does, so the bus's right is the screen's left.
func sway(push: Vector2, delta: float) -> void:
	if Settings.reduce_motion:
		_lean = Vector2.ZERO
		_velocity = Vector2.ZERO
	else:
		var step := minf(delta, STEP_MAX)
		var rest := Vector2(-push.x * TILT_GAIN, push.y * SINK_GAIN) * _gain
		var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * SHAKE
		var pull := (rest - _lean) * _stiffness - _velocity * _damping
		_velocity += (pull + shake * push.length()) * step
		_lean += _velocity * step
		_lean.x = clampf(_lean.x, -TILT_MAX, TILT_MAX)
		_lean.y = clampf(_lean.y, -SINK_MAX, SINK_MAX)
	var head := %Head as Control
	head.rotation = _lean.x
	head.position.y = _lean.y
	(%Stand as Control).queue_redraw()


## How far the head leans now: x the tip in radians, y pixels down.
func get_lean() -> Vector2:
	return _lean


## Brings it in as just given: it grows from the bottom of its base, a little past its size
## and back, as it fades in, and the head wobbles as it lands. Under Reduce motion it only
## fades in.
func appear() -> void:
	var stand := %Stand as Control
	if _appear:
		_appear.kill()
	stand.modulate.a = 0.0
	_appear = create_tween().set_parallel()
	_appear.tween_property(stand, "modulate:a", 1.0, APPEAR_FADE_SECONDS)
	if Settings.reduce_motion:
		return
	stand.scale = Vector2.ONE * APPEAR_SCALE
	(
		_appear
		. tween_property(stand, "scale", Vector2.ONE, APPEAR_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	_velocity += APPEAR_KICK * Vector2(1.0 if randf() < 0.5 else -1.0, 1.0)


# The base, and the spring from its foot to wherever the head's neck is now, drawn on the
# stand so they grow with it.
func _draw_stand() -> void:
	var stand := %Stand as Control
	var neck := (%Head as Control).get_transform() * NECK
	var along := neck - FOOT
	var side := along.orthogonal().normalized() * COIL_REACH
	var points := PackedVector2Array([FOOT])
	for coil: int in COILS:
		var reach := side if coil % 2 == 0 else -side
		points.append(FOOT + along * ((coil + 0.5) / COILS) + reach)
	points.append(neck)
	stand.draw_polyline(points, SPRING_COLOR, SPRING_WIDTH, true)
	stand.draw_rect(BASE, PhotoBadge.FILL_COLOR)
	stand.draw_rect(BASE, PhotoBadge.RIM_COLOR, false, 1.0)


func _show() -> void:
	if not gadget:
		return
	(%Badge as PhotoBadge).show_icon(gadget.icon, BADGE_SIZE, BADGE_PAD)
	(%Tooltip as Tooltip).title = gadget.title
	(%Tooltip as Tooltip).sentence = gadget.description


func _on_mouse_entered() -> void:
	if not Settings.reduce_motion:
		_velocity.x += FLICK
