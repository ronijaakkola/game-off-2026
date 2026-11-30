class_name PassengerPhoto
extends Control
## A passenger's portrait as a small photo: a thin white frame tilted a little at random,
## over a blurred background in their [Race]'s backdrop colour. It takes its portrait from
## [member studio] while it is in the tree and gives it back when it leaves, so a freed
## photo frees its slot. When the studio is full it waits for the next free slot. Without
## a studio or a passenger the frame stays empty. While the passenger rides, it shows on
## the portrait every frame whether they are asleep, how angry or content their mood makes
## them, what they are eating or drinking, the push they feel on the bus and how hard
## they sweat. As they ask for something the photo gives a small springy pop
## ([method nudge]).
## The framed photo is drawn at [constant FRAME_SIZE] and scaled to the photo's minimum
## size, so a scene can make it smaller. Their type's badges ([member PassengerType.badges])
## sit in a row from the photo's top left corner, a little past it, tilted with it, and the
## pointer over one shows a tooltip with the type's name and description. A returning
## passenger ([member Passenger.returning]) wears a badge for it after those, and a flag
## badge joins them while a quest is about the passenger, its tooltip saying what the quest
## asks. A VIP's photo shines ([PhotoShine]) over a backdrop of its own, and someone the
## player doesn't know yet ([BossPassenger]) is their outline in the dark under a question
## mark ([PhotoMark]). With
## [member flat] on, it is a flat square with rounded corners instead, as big as the minimum
## size, with no frame and no tilt.

const BADGE := preload("res://game/passengers/photo_badge.tscn")
const TOOLTIP := preload("res://ui/tooltip/tooltip.tscn")
const FLAG := preload("res://shared/icons/flag.svg")
## A returning passenger's badge, and what its tooltip says.
const RETURNING := preload("res://shared/icons/undo_2.svg")
const RETURNING_TITLE := "Returning passenger"
const RETURNING_TEXT := (
	"They loved their last ride and came back. They pay 10% more, or 50% with the Loyalty "
	+ "program."
)
## A badge's size, the gap between its rim and its icon, and how far the badges reach past
## the photo's top left corner, in pixels, on a photo [constant BADGE_PHOTO_SIZE] wide.
## On a bigger photo they all grow, [constant BADGE_GROWTH] as fast as the photo.
const BADGE_SIZE := 15.0
const BADGE_PAD := 3.0
const BADGE_OVERHANG := 4.0
const BADGE_PHOTO_SIZE := 32.0
const BADGE_GROWTH := 0.5
## The framed photo's size as laid out in its scene, in pixels.
const FRAME_SIZE := 50.0
## The flat photo's corner radius by default, in pixels, and at most this share of its
## width, so a small one stays a rounded square.
const FLAT_RADIUS := 8
const FLAT_RADIUS_SHARE := 0.25
## The photo's tilt, in degrees either way.
const TILT_MIN := 0.5
const TILT_MAX := 2.0
## The nudge as a request opens: the photo is knocked [constant NUDGE_KICK] bigger and rings
## back on a spring at [constant NUDGE_FREQUENCY] swings a second, dying away at
## [constant NUDGE_DAMPING] a second, so it peaks about 8 % bigger after 0.07 s, dips 2 %
## under once and is still within [constant NUDGE_SECONDS]. Each nudge is its own: the
## knock and the spring's pace vary by up to [constant NUDGE_SPREAD] either way, and the
## photo is knocked [constant NUDGE_TWIST_MIN] to [constant NUDGE_TWIST_MAX] degrees to
## either side on the same spring, so it peaks 6 to 10 % bigger and 1 to 3 degrees round.
const NUDGE_KICK := 0.15
const NUDGE_FREQUENCY := 2.5
const NUDGE_DAMPING := 7.5
const NUDGE_SECONDS := 0.6
const NUDGE_SPREAD := 0.15
const NUDGE_TWIST_MIN := 2.0
const NUDGE_TWIST_MAX := 5.0
## How angry each mood looks on the portrait; the others look calm.
const MOOD_ANGER: Dictionary[Passenger.Mood, float] = {
	Passenger.Mood.ANNOYED: 0.5,
	Passenger.Mood.FURIOUS: 1.0,
}

## Whether the photo is a flat rounded square rather than a tilted, framed print. Set it
## in the scene that uses the photo; it applies once, when the photo is ready.
@export var flat := false
## The flat photo's corner radius, in pixels, at most [constant FLAT_RADIUS_SHARE] of its
## width. Set it in the scene that uses the photo, as [member flat].
@export var flat_radius := FLAT_RADIUS
## Whether it wears badges. A photo too small for them, as in a quest's row, turns it off.
@export var badged := true
## Whether the passenger rides the bus, so their portrait leans with its pushes. Their
## card sets it; while they wait at a planet it stays off, and so does the portrait.
var riding := false:
	set(value):
		riding = value
		set_process(value)
## Whether they dance whatever they are doing, as after a five-star ride.
var cheering := false

## How opaque the photo's parents make it, for a parent that fades it to set. The
## portrait's colours are premultiplied by its alpha, so they fade along with it; without
## that a see-through portrait shows white.
var opacity := 1.0:
	set(value):
		opacity = value
		var shade := Color(value, value, value)
		(%Photo as TextureRect).self_modulate = shade

## Where the portrait is rendered.
var studio: PortraitStudio:
	set(value):
		_give_back()
		studio = value
		if is_node_ready():
			_show()
var passenger: Passenger:
	set(value):
		_give_back()
		passenger = value
		_requests_seen = -1
		if is_node_ready():
			_show()

# The tile of the studio's render this photo shows, or null.
var _photo: AtlasTexture
# The passenger's quest line the badges were last made for.
var _quest_line := ""
# The passenger's type the photo was last made for.
var _type: PassengerType
# How many requests the passenger had opened when last looked at, or -1 before the first
# look, so one already open as the photo shows doesn't nudge.
var _requests_seen := -1
var _nudging: Tween
# This nudge's knock, as a share of the photo's size, its swings a second and its twist
# in radians.
var _nudge_kick := 0.0
var _nudge_frequency := 0.0
var _nudge_twist := 0.0
# The photo's tilt at rest, in radians.
var _tilt := 0.0


func _ready() -> void:
	set_process(riding)
	if flat:
		_flatten()
	else:
		var tilt := randf_range(TILT_MIN, TILT_MAX) * (1.0 if randf() < 0.5 else -1.0)
		var frame := %Frame as Control
		_tilt = deg_to_rad(tilt)
		frame.rotation = _tilt
		# Scaled about its centre, which is also where it tilts.
		frame.scale = Vector2.ONE * custom_minimum_size.x / FRAME_SIZE
		frame.position = (custom_minimum_size - Vector2.ONE * FRAME_SIZE) * 0.5
	_backdrop().set_shader_parameter(&"seed", randf() * 100.0)
	_show()


func _process(_delta: float) -> void:
	if passenger and passenger.type != _type:
		# Dressed anew, as The Boss is in what was fetched: it grows onto their portrait.
		if get_portrait():
			get_portrait().props.dress(passenger.type, true)
		_show_badges()
	if passenger and passenger.quest_line != _quest_line:
		_show_badges()
	if passenger:
		if _requests_seen >= 0 and passenger.requests_opened > _requests_seen:
			nudge()
		_requests_seen = passenger.requests_opened
	var portrait := get_portrait()
	if not portrait:
		return
	portrait.asleep = passenger.asleep
	portrait.anger = maxf(MOOD_ANGER.get(passenger.get_mood(), 0.0), passenger.cause.get_glare())
	portrait.content = passenger.get_mood() == Passenger.Mood.HAPPY
	portrait.action = passenger.action
	portrait.dancing = passenger.dancing > 0.0 or cheering
	portrait.felt_acceleration = studio.felt_acceleration if riding else Vector2.ZERO
	portrait.sweat = studio.sweat if riding else 0.0


## The photo and its badges pop a little bigger about its centre, twisting a little, and
## spring back, to catch the eye, never quite the same way twice. Nothing moves under Reduce motion.
func nudge() -> void:
	if Settings.reduce_motion:
		return
	if _nudging:
		_nudging.kill()
	_nudge_kick = NUDGE_KICK * randf_range(1.0 - NUDGE_SPREAD, 1.0 + NUDGE_SPREAD)
	_nudge_frequency = NUDGE_FREQUENCY * randf_range(1.0 - NUDGE_SPREAD, 1.0 + NUDGE_SPREAD)
	_nudge_twist = deg_to_rad(randf_range(NUDGE_TWIST_MIN, NUDGE_TWIST_MAX))
	if flat:
		_nudge_twist = 0.0
	elif randf() < 0.5:
		_nudge_twist = -_nudge_twist
	_nudging = create_tween()
	_nudging.tween_method(_set_nudge, 0.0, NUDGE_SECONDS, NUDGE_SECONDS)
	_nudging.tween_callback(_set_nudge.bind(0.0))


## The photo's tile of the studio's render, or null while it has none.
func get_photo() -> Texture2D:
	return _photo


## The portrait the photo shows, or null while it has none.
func get_portrait() -> AlienPortrait:
	return studio.get_lent_portrait(self) if studio else null


func _show() -> void:
	_show_badges()
	if not passenger:
		return
	var adrift := Castaway.is_castaway(passenger)
	var color := (
		Castaway.get_space_color(passenger) if adrift else Race.BACKDROP_COLORS[passenger.race]
	)
	if Vip.is_vip(passenger):
		color = Vip.BACKDROP
		if (%Photo as Control).get_child_count() == 0:
			(%Photo as Control).add_child(PhotoShine.new())
	if BossPassenger.is_unknown(passenger):
		color = TransmissionScreen.SHADOW_BACKDROP
		if (%Photo as Control).get_child_count() == 0:
			(%Photo as Control).add_child(PhotoMark.new())
	_backdrop().set_shader_parameter(&"backdrop_color", color)
	_backdrop().set_shader_parameter(&"space", adrift)
	if studio and not _photo and is_inside_tree():
		studio.lend(self, passenger.look, passenger.type, _on_lent)


# The studio lent the photo its tile, or took it back with null.
func _on_lent(photo: AtlasTexture) -> void:
	_photo = photo
	(%Photo as TextureRect).texture = photo
	# Someone the player doesn't know yet is only their outline in the dark.
	if photo and BossPassenger.is_unknown(passenger):
		TransmissionScreen.dress(get_portrait(), null, true)


# One badge for each of the passenger's type's, one for coming back, then a flag while a
# quest is about them, or none without a passenger.
func _show_badges() -> void:
	var badges := %Badges as Control
	for badge: Node in badges.get_children():
		badges.remove_child(badge)
		badge.queue_free()
	_quest_line = passenger.quest_line if passenger else ""
	_type = passenger.type if passenger else null
	# A badge would say who someone the player doesn't know yet is.
	if not passenger or not badged or BossPassenger.is_unknown(passenger):
		return
	var type := passenger.type
	for texture: Texture2D in type.badges:
		badges.add_child(_make_badge(texture, type.display_name, type.description))
	if passenger.returning:
		badges.add_child(_make_badge(RETURNING, RETURNING_TITLE, RETURNING_TEXT))
	if not _quest_line.is_empty():
		badges.add_child(_make_badge(FLAG, "Quest", _quest_line))
	var grow := _badge_growth()
	badges.size = badges.get_combined_minimum_size()
	badges.position = -Vector2.ONE * roundf(BADGE_OVERHANG * grow)
	# They turn about the photo's centre, as the frame does, so they stay on its corner.
	badges.pivot_offset = custom_minimum_size * 0.5 - badges.position
	badges.rotation = (%Frame as Control).rotation


# A badge showing [param texture], with a tooltip of [param title] and [param sentence]
# when there is a sentence.
func _make_badge(texture: Texture2D, title: String, sentence: String) -> PhotoBadge:
	var grow := _badge_growth()
	var badge := BADGE.instantiate() as PhotoBadge
	# Whole pixels each side, so the icon sits dead centre.
	badge.show_icon(texture, roundf(BADGE_SIZE * grow), roundf(BADGE_PAD * grow))
	if not sentence.is_empty():
		# It takes the pointer for its tooltip and passes it on, so the row or card
		# under it still sees the pointer and its clicks.
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		var tooltip := TOOLTIP.instantiate() as Tooltip
		tooltip.target = badge
		tooltip.title = title
		tooltip.sentence = sentence
		badge.add_child(tooltip)
	return badge


# How much bigger the badges are than on a photo BADGE_PHOTO_SIZE wide.
func _badge_growth() -> float:
	return lerpf(1.0, custom_minimum_size.x / BADGE_PHOTO_SIZE, BADGE_GROWTH)


# The photo [param seconds] into a nudge: a spring knocked outward and left to ring.
func _set_nudge(seconds: float) -> void:
	var swing := sin(TAU * _nudge_frequency * seconds) * exp(-NUDGE_DAMPING * seconds)
	var grown := 1.0 + _nudge_kick * swing
	var frame := %Frame as Control
	frame.scale = Vector2.ONE * grown * (1.0 if flat else custom_minimum_size.x / FRAME_SIZE)
	frame.rotation = _tilt + _nudge_twist * swing
	var badges := %Badges as Control
	badges.scale = Vector2.ONE * grown
	badges.rotation = frame.rotation


func _give_back() -> void:
	if studio:
		studio.take_back(self)


# The frame becomes a rounded mask as big as the photo, and the backdrop and portrait fill
# it, clipped to its corners.
func _flatten() -> void:
	var frame := %Frame as Control
	var mask := StyleBoxFlat.new()
	mask.set_corner_radius_all(mini(flat_radius, roundi(custom_minimum_size.x * FLAT_RADIUS_SHARE)))
	frame.add_theme_stylebox_override(&"panel", mask)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.position = Vector2.ZERO
	frame.size = custom_minimum_size
	for child: Control in [%Backdrop, %Photo]:
		child.position = Vector2.ZERO
		child.size = custom_minimum_size


func _backdrop() -> ShaderMaterial:
	return (%Backdrop as ColorRect).material as ShaderMaterial
