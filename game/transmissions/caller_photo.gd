class_name CallerPhoto
extends Control
## A transmission's caller as a small photo, as on the call notice: their portrait in a
## rounded square over a blurred backdrop, framed in their skin colour, dressed as the
## [TransmissionScreen] dresses them. A caller the player doesn't know yet is only their
## outline in the dark room, with a question mark over it; one who sits in the dark, as
## the boss does, is the outline alone. It takes its portrait from [member studio] while it
## is in the tree ([method PortraitStudio.lend]), which takes it back when it leaves; when
## the studio is full it waits for the next free slot. Without a studio or a caller the
## square stays empty. While [member talking], the portrait bobs in its frame and looks
## out, as on the [TransmissionScreen].

## How far the portrait dips as it bobs while talking, as a share of the photo's height.
const TALK_DIP := 0.06

## How round the photo's corners are, in pixels.
@export var corner_radius := 8

## Where the portrait is rendered. Set it before the photo enters the tree.
var studio: PortraitStudio
## Whether the caller is talking. The bob blends in and out.
var talking := false:
	set(value):
		talking = value
		set_process(true)

var _caller: Transmission
var _known := true
var _talk := 0.0
var _talk_time := 0.0


func _ready() -> void:
	for panel: Panel in [%Mask, %Border]:
		var style := panel.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
		style.set_corner_radius_all(corner_radius)
		panel.add_theme_stylebox_override(&"panel", style)
	_show()
	set_process(false)


func _process(delta: float) -> void:
	var still := Settings.reduce_motion
	_talk = move_toward(
		_talk, 1.0 if talking and not still else 0.0, delta * TransmissionScreen.TALK_BLEND
	)
	_talk_time += delta
	var t := _talk_time * TransmissionScreen.TALK_SPEED
	var bob := absf(sin(t)) * (0.7 + 0.3 * sin(t * 0.29)) * _talk
	# Down, not up: the bust is cut off at the bottom, and the frame's backdrop is above.
	(%Photo as Control).position.y = bob * size.y * TALK_DIP
	if talking and studio:
		var portrait := studio.get_lent_portrait(self)
		if portrait:
			portrait.look_toward(Vector2.ZERO)
	if not talking and is_zero_approx(_talk):
		set_process(false)


## Shows [param caller], or with [param known] off, their outline and a question mark.
func show_caller(caller: Transmission, known: bool) -> void:
	if studio:
		studio.take_back(self)
	_caller = caller
	_known = known
	if is_node_ready():
		_show()


func _show() -> void:
	if not _caller:
		return
	var dark := _is_dark()
	(%Mark as Control).visible = not _known
	var backdrop := (%Backdrop as ColorRect).material as ShaderMaterial
	backdrop.set_shader_parameter(
		&"backdrop_color", TransmissionScreen.get_backdrop_color(_caller, dark)
	)
	backdrop.set_shader_parameter(&"space", TransmissionScreen.is_in_space(_caller, dark))
	var border := (%Border as Panel).get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	border.border_color = TransmissionScreen.get_frame_color(_caller, dark)
	(%Border as Panel).add_theme_stylebox_override(&"panel", border)
	if studio and not studio.get_lent_portrait(self) and is_inside_tree():
		studio.lend(self, _caller.look, _caller.type, _on_lent)


# The studio lent the photo its tile, or took it back with null.
func _on_lent(photo: AtlasTexture) -> void:
	if photo:
		TransmissionScreen.dress(studio.get_lent_portrait(self), _caller, _is_dark())
	(%Photo as TextureRect).texture = photo


func _is_dark() -> bool:
	return _caller.shadowed or not _known
