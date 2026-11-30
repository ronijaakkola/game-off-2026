class_name CameraRig
extends Node3D
## An RTS camera. WASD, the arrow keys or the pointer at a window edge (unless
## [code]Settings.edge_scroll[/code] is off) pan it across the orbit plane, holding the
## middle mouse button drags it (the camera eases after the pointer at
## [member drag_smoothing] and settles with the point it grabbed under it), as does the
## left button once the pointer has moved [constant DRAG_START_PIXELS], so a left click
## still clicks, and the mouse wheel zooms it toward the point under the pointer. A drag
## starts only on the map: one that starts on a panel, which takes the press, doesn't.
## This node sits at the point the camera looks at, and its rotation is the viewing angle;
## its shot, %Shot, sits [member distance] back along that angle, and the scene's
## PhantomCameraHost moves the camera to it. In a window narrower than the project's base
## aspect it sits farther back by [method get_view_scale], so the map keeps the base's
## width across and its size beside the HUD, and shows more top to bottom.
## The look-at point stays within [member bounds_radius] of [member bounds_center], and the
## zoom between [member min_distance] and [member max_distance]. A zoom eases the look-at
## point and the distance to their target; a pan eases its speed and moves the look-at point
## and its target together, so zooming mid-pan doesn't hold the pan back.
## [method focus] hands the camera to a second shot, %FocusShot, which follows a target
## from the same angle, centred in [member focus_rect]. It comes close enough that the
## target's body fills a share of the rect's height that grows with the body's radius, so a
## bigger body looks bigger, but stays far enough back that its widest part, such as rings,
## fits across the rect. The host blends to it and, on [method release_focus], back to
## %Shot, which waited where it was: pan and zoom do nothing while the rig is focused.
## While [member locked], they do nothing either, so a script can move the look-at point
## with [method move_to].

## The camera has finished blending in to a focused target, and follows it from here on.
signal focus_blend_finished

## %FocusShot's priority while focused, over %Shot's.
const FOCUSED_PRIORITY := 2
## How far the pointer moves with the left button down before it drags the camera, in
## pixels: less is a click.
const DRAG_START_PIXELS := 4.0
## Seconds [method glide_to] takes, easing in and out, as the camera's glide on a warp does
## ([SystemJump]).
const GLIDE_SECONDS := 0.7

## How far from [member bounds_center] the look-at point may go, on the orbit plane.
@export_range(0.0, 200.0, 0.1, "or_greater") var bounds_radius := 20.0
## The closest zoom.
@export_range(1.0, 200.0, 0.1, "or_greater") var min_distance := 12.0
## The farthest zoom.
@export_range(1.0, 400.0, 0.1, "or_greater") var max_distance := 60.0
## The zoom at the start, from the shot to the look-at point.
@export_range(1.0, 400.0, 0.1, "or_greater") var distance := 40.0
## Pan speed, in multiples of the zoom distance per second, so a pan crosses the same share
## of the screen at any zoom.
@export_range(0.0, 5.0, 0.01) var pan_speed := 0.6
## How close to a window edge, in pixels, the pointer pans the camera. 0 turns edge scrolling off.
@export_range(0.0, 100.0, 1.0) var edge_scroll_margin := 12.0
## Seconds the pointer has to stay at a window edge before the camera pans, when it got
## there from a panel, so a pointer that overshoots a panel's button doesn't pan.
@export_range(0.0, 2.0, 0.05) var edge_scroll_delay := 0.4
## How recently, in seconds, the pointer must have been over a Control for it to count as
## coming from a panel.
@export_range(0.0, 2.0, 0.05) var edge_scroll_from_panel := 0.3
## How much one wheel notch changes the zoom distance, as a share of it.
@export_range(0.0, 0.5, 0.01) var zoom_step := 0.12
## How fast pan and zoom catch up with their target. Higher is snappier.
@export_range(0.1, 100.0, 0.1, "or_greater") var smoothing := 5.0
## How fast the camera catches up with a drag, and settles after one. Higher is snappier.
@export_range(0.1, 100.0, 0.1, "or_greater") var drag_smoothing := 40.0
@export_group("Focus")
## How much of [member focus_rect]'s height a focused body fills, edge to edge, at
## [member focus_radius_min] and smaller.
@export_range(0.05, 1.0, 0.01) var focus_fill_min := 0.32
## The same at [member focus_radius_max] and larger. In between, it grows linearly.
@export_range(0.05, 1.0, 0.01) var focus_fill_max := 0.5
@export_range(0.0, 100.0, 0.01, "or_greater") var focus_radius_min := 0.15
@export_range(0.0, 100.0, 0.01, "or_greater") var focus_radius_max := 1.0
## How much of [member focus_rect]'s width a focused target's widest part may take.
@export_range(0.05, 1.0, 0.01) var focus_width_share := 0.92

## The part of the screen a focused target is framed in, in viewport pixels. Empty frames it
## in the whole viewport. Read every frame, so a parent can follow a window resize.
var focus_rect := Rect2()
## The centre of the area the look-at point stays in, in the parent's space: its origin
## unless the map is zoomed.
var bounds_center := Vector3.ZERO
## Whether pan, drag and zoom are off, as while the map zooms out.
var locked := false:
	set(value):
		locked = value
		_dragging = _dragging and not value

## While set, the look-at point moves only sideways, along screen right through
## [member bounds_center] and no further than [member bounds_radius] either way, and the
## wheel doesn't zoom: how the star chart pans.
var sideways_only := false
var _target_position := Vector3.ZERO
var _target_distance := 0.0
# How fast the look-at point eases to its target: drag_smoothing after a drag, smoothing
# after a zoom, which eases the look-at point and the distance together.
var _position_smoothing := 0.0
# How fast the pan moves the look-at point, in the parent's space, per second.
var _pan_velocity := Vector3.ZERO
# Edge scrolling waits for the pointer to move inside the window: before that its position is
# unknown, and after it leaves, the last position may sit on the edge it left through.
var _pointer_inside := false
var _pointer_position := Vector2.ZERO
# Seconds since the pointer was last over a Control.
var _since_over_panel := INF
# Seconds the pointer has been at an edge this time, and whether it got there from a panel.
var _at_edge_seconds := 0.0
var _edge_from_panel := false
# The direction edge scrolling pans in this frame, once any delay is over.
var _edge_scroll := Vector2.ZERO
# While the drag button is held, the point on the orbit plane that was under the pointer
# when it went down, which the drag keeps under the pointer.
var _dragging := false
var _grab_point := Vector3.ZERO
# Where a left-button drag went down, and whether the pointer has moved far enough from
# there to drag; a middle-button drag drags at once.
var _drag_from := Vector2.ZERO
var _drag_moved := false
var _focus_target: Node3D
var _focus_radius := 0.0
var _focus_reach := 0.0
# The blend both shots use, and the seconds it takes as the scene sets it.
var _blend: PhantomCameraTween
var _focus_seconds := 0.0
# What the look-at point glides onto, null while it isn't gliding, where it set out from,
# and the seconds since.
var _glide_target: Node3D
var _glide_from := Vector3.ZERO
var _glide_time := 0.0


func _ready() -> void:
	_target_position = _clamp_to_bounds(position)
	_target_distance = clampf(distance, min_distance, max_distance)
	distance = _target_distance
	_position_smoothing = smoothing
	_place_shot()
	var focus_shot := %FocusShot as PhantomCamera3D
	# The rig's own copy, since the scene's is shared by every rig made from it.
	_blend = focus_shot.tween_resource.duplicate() as PhantomCameraTween
	focus_shot.tween_resource = _blend
	(%Shot as PhantomCamera3D).tween_resource = _blend
	_focus_seconds = _blend.duration
	focus_shot.tween_completed.connect(focus_blend_finished.emit)
	get_window().mouse_exited.connect(_on_pointer_lost)
	get_window().focus_exited.connect(_on_focus_lost)


# _input, not _unhandled_input: a Control under the pointer must not hide where it is, or
# take the drag's motion and its release from it.
func _input(event: InputEvent) -> void:
	# The arrow keys pan, so the button last clicked lets go of focus rather than show its
	# ring as they move it.
	if event.is_pressed() and _is_pan(event):
		FocusRing.drop_hidden()
	var motion := event as InputEventMouseMotion
	if motion:
		_pointer_inside = true
		_pointer_position = motion.position
		_drag_moved = _drag_moved or motion.position.distance_to(_drag_from) >= DRAG_START_PIXELS
		if _dragging and _drag_moved:
			_drag_to(motion.position)
	var button := event as InputEventMouseButton
	var drag_button := button and (button.is_action(&"camera_drag") or _is_left(button))
	if drag_button and not button.pressed:
		_dragging = false


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if not wheel or not wheel.pressed or is_focused() or locked or sideways_only:
		return
	# A touchpad sends fractions of a notch in factor; a wheel sends 1 or 0.
	var notches := wheel.factor if wheel.factor > 0.0 else 1.0
	if _is_left(wheel):
		# Not handled: the click still goes on to pick what is under it.
		_start_drag(wheel.position, false)
		return
	if event.is_action(&"camera_drag"):
		_start_drag(wheel.position, true)
	elif event.is_action(&"camera_zoom_in"):
		_zoom(1.0 - zoom_step * notches, wheel.position)
	elif event.is_action(&"camera_zoom_out"):
		_zoom(1.0 + zoom_step * notches, wheel.position)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var keys := Input.get_vector(
		&"camera_pan_left", &"camera_pan_right", &"camera_pan_forward", &"camera_pan_back"
	)
	_edge_scroll = _delayed_edge_scroll(delta)
	var input := (keys + _edge_scroll).limit_length(1.0)
	if locked:
		input = Vector2.ZERO
	if is_focused():
		input = Vector2.ZERO
		_place_focus_shot()
	# The keys take over from a glide; the pointer at the edge, where the bus's badge is
	# clicked, waits for it.
	if _glide_target:
		_glide(delta, keys)
	if _glide_target:
		input = Vector2.ZERO
	# Screen right and screen down, laid flat on the orbit plane.
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var back := Vector3(basis.z.x, 0.0, basis.z.z).normalized()
	var pan_target := (right * input.x + back * input.y) * pan_speed * distance
	var weight := 1.0 - exp(-smoothing * delta)
	_pan_velocity = _pan_velocity.lerp(pan_target, weight)
	var step := _pan_velocity * delta
	_target_position = _clamp_to_bounds(_target_position + step)
	var follow := 1.0 - exp(-_position_smoothing * delta)
	position = _clamp_to_bounds(position + step).lerp(_target_position, follow)
	distance = lerpf(distance, _target_distance, weight)
	_place_shot()


## Hands the camera to %FocusShot, which follows [param target], a body of
## [param radius] whose widest part, such as rings, reaches [param reach] from its centre.
## Focusing on another target moves the shot on to it. The camera blends there, or cuts
## under Reduce motion.
func focus(target: Node3D, radius: float, reach: float) -> void:
	_focus_target = target
	_focus_radius = radius
	_focus_reach = maxf(reach, radius)
	var shot := %FocusShot as PhantomCamera3D
	shot.follow_target = target
	_place_focus_shot()
	_set_blend()
	shot.priority = FOCUSED_PRIORITY


## Gives the camera back to %Shot, which is where it was before [method focus].
func release_focus() -> void:
	_focus_target = null
	_set_blend()
	(%FocusShot as PhantomCamera3D).priority = 0


func is_focused() -> bool:
	return _focus_target != null


## Starts a drag from [param screen_point], as a press on the map does, for whoever takes
## the press instead: [param at_once], or once the pointer has moved far enough.
func grab(screen_point: Vector2, at_once := false) -> void:
	if not locked and not is_focused():
		_start_drag(screen_point, at_once)


## Whether the player is dragging the camera now.
func is_dragging() -> bool:
	return _dragging and _drag_moved


## The screen direction the pointer at a window edge pans in now, -1, 0 or 1 on each axis.
func get_edge_scroll() -> Vector2:
	return Vector2.ZERO if locked or is_focused() else _edge_scroll


## Sets the zoom at once to [param value], within [member min_distance] and
## [member max_distance], for a script that moves the camera.
func set_distance(value: float) -> void:
	_target_distance = clampf(value, min_distance, max_distance)
	distance = _target_distance
	_place_shot()


## Eases the zoom to [param to], within [member min_distance] and [member max_distance], as
## the wheel does.
func zoom_to(to: float) -> void:
	_target_distance = clampf(to, min_distance, max_distance)


## Puts the look-at point at [param point] at once, within the bounds, and stops any pan
## or glide.
func move_to(point: Vector3) -> void:
	_glide_target = null
	_pan_velocity = Vector3.ZERO
	_target_position = _clamp_to_bounds(point)
	position = _target_position
	_place_shot()


## Puts the look-at point on [param target] at once, within the bounds, as
## [method move_to] does.
func cut_to(target: Node3D) -> void:
	move_to(_on_plane(target))


## Glides the look-at point onto [param target] over [constant GLIDE_SECONDS], easing in
## and out, following it as it moves, and stops any pan. The pan keys, a drag or a zoom
## take over from it; edge scrolling waits until it ends. Under Reduce motion it cuts
## there, as [method cut_to] does.
func glide_to(target: Node3D) -> void:
	if Settings.reduce_motion:
		cut_to(target)
		return
	_pan_velocity = Vector3.ZERO
	_glide_target = target
	_glide_from = position
	_glide_time = 0.0


# One frame of glide_to(): the look-at point from where it set out toward where the target
# is now, eased in and out, unless a pan, a focus or the target leaving ends it first.
func _glide(delta: float, pan: Vector2) -> void:
	if pan != Vector2.ZERO or is_focused() or not is_instance_valid(_glide_target):
		_glide_target = null
		return
	_glide_time += delta
	var done := clampf(_glide_time / GLIDE_SECONDS, 0.0, 1.0)
	var point := _glide_from.lerp(_on_plane(_glide_target), smoothstep(0.0, 1.0, done))
	_target_position = _clamp_to_bounds(point)
	position = _target_position
	if done >= 1.0:
		_glide_target = null


# Where [param target] is, at the look-at point's height.
func _on_plane(target: Node3D) -> Vector3:
	var at := target.global_position
	return Vector3(at.x, position.y, at.z)


## How much of [member focus_rect]'s height a body of [param radius] fills when focused,
## unless its widest part needs the camera further back.
func get_focus_fill(radius: float) -> float:
	var weight := inverse_lerp(focus_radius_min, focus_radius_max, radius)
	return lerpf(focus_fill_min, focus_fill_max, clampf(weight, 0.0, 1.0))


## How much farther back than [member distance] %Shot sits: 1 at the project's base
## aspect or wider, where the field of view's height is what the base sees and the extra
## width shows more of the map, and more in a narrower window, as the base's width across
## would otherwise be cut off at the sides. [member distance] and its limits stay the base's.
func get_view_scale() -> float:
	var screen := get_viewport().get_visible_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return 1.0
	var base_aspect := (
		float(ProjectSettings.get_setting(&"display/window/size/viewport_width"))
		/ float(ProjectSettings.get_setting(&"display/window/size/viewport_height"))
	)
	return maxf(1.0, base_aspect * screen.y / screen.x)


## Seconds the camera takes to blend in to a focused target.
func get_focus_seconds() -> float:
	return _focus_seconds


# The blend between the shots is a cut under Reduce motion.
func _set_blend() -> void:
	_blend.duration = 0.0 if Settings.reduce_motion else _focus_seconds


# Back along the rig's angle as far as the farther of two needs: the body filling its
# share of the rect's height, and its widest part fitting across the rect. Then to the side
# and up or down so it sits at the rect's centre. The camera keeps its height, so the field
# of view is vertical and the width follows the aspect. A following shot is top level, so
# it gets the rig's angle here rather than from its parent.
func _place_focus_shot() -> void:
	var shot := %FocusShot as PhantomCamera3D
	var camera := get_viewport().get_camera_3d()
	var half_height := tan(deg_to_rad(camera.fov if camera else 30.0) * 0.5)
	var screen := get_viewport().get_visible_rect().size
	var space := focus_rect if focus_rect.has_area() else Rect2(Vector2.ZERO, screen)
	# Pixels per world unit at a depth of one unit.
	var pixels_per_unit := screen.y / (2.0 * half_height)
	var fill := get_focus_fill(_focus_radius)
	var depth := maxf(
		2.0 * _focus_radius * pixels_per_unit / (fill * space.size.y),
		2.0 * _focus_reach * pixels_per_unit / (focus_width_share * space.size.x)
	)
	var center := space.get_center()
	var across := center.x / screen.x * 2.0 - 1.0
	var up := 1.0 - center.y / screen.y * 2.0
	var shift_x := -across * depth * half_height * screen.x / screen.y
	var shift_y := -up * depth * half_height
	shot.global_basis = global_basis
	shot.follow_offset = (
		global_basis.z * depth + global_basis.x * shift_x + global_basis.y * shift_y
	)


# The edge scrolling direction, held at zero for edge_scroll_delay when the pointer reached the edge
# from a panel. Moving off the edge starts the wait again.
func _delayed_edge_scroll(delta: float) -> Vector2:
	var over_panel := get_viewport().gui_get_hovered_control() != null
	_since_over_panel = 0.0 if over_panel else _since_over_panel + delta
	var direction := _edge_scroll_input()
	if direction == Vector2.ZERO:
		_at_edge_seconds = 0.0
		return direction
	if _at_edge_seconds == 0.0:
		_edge_from_panel = _since_over_panel <= edge_scroll_from_panel
	_at_edge_seconds += delta
	if _edge_from_panel and _at_edge_seconds < edge_scroll_delay:
		return Vector2.ZERO
	return direction


# Screen directions to pan in, -1, 0 or 1 on each axis, from the pointer at the edges.
func _edge_scroll_input() -> Vector2:
	if not Settings.edge_scroll or edge_scroll_margin <= 0.0 or not _pointer_inside or _dragging:
		return Vector2.ZERO
	var rect := get_viewport().get_visible_rect()
	var direction := Vector2.ZERO
	if _pointer_position.x < rect.position.x + edge_scroll_margin:
		direction.x = -1.0
	elif _pointer_position.x > rect.end.x - edge_scroll_margin:
		direction.x = 1.0
	if _pointer_position.y < rect.position.y + edge_scroll_margin:
		direction.y = -1.0
	elif _pointer_position.y > rect.end.y - edge_scroll_margin:
		direction.y = 1.0
	return direction


# Grabs the plane point under screen_point, dragging at once when [param moved], or once
# the pointer has moved far enough. While the button is held the window keeps getting the
# pointer's motion past its edge, so a drag doesn't stop there.
func _start_drag(screen_point: Vector2, moved: bool) -> void:
	var offset: Variant = _plane_offset(screen_point)
	if offset == null:
		return
	var per_distance: Vector3 = offset
	_grab_point = position + per_distance * distance
	_drag_from = screen_point
	_drag_moved = moved
	_dragging = true


static func _is_left(button: InputEventMouseButton) -> bool:
	return button.button_index == MOUSE_BUTTON_LEFT


static func _is_pan(event: InputEvent) -> bool:
	for action: StringName in [
		&"camera_pan_left", &"camera_pan_right", &"camera_pan_forward", &"camera_pan_back"
	]:
		if event.is_action(action):
			return true
	return false


# Moves the look-at point's target so the grabbed point is under screen_point once the
# camera settles; _process eases the look-at point after it. Against the bounds, the grab
# holds still: coming back into range picks the drag up where the pointer is.
func _drag_to(screen_point: Vector2) -> void:
	_glide_target = null
	var offset: Variant = _plane_offset(screen_point)
	if is_focused() or offset == null:
		_dragging = false
		return
	var per_distance: Vector3 = offset
	_target_position = _clamp_to_bounds(_grab_point - per_distance * _target_distance)
	_position_smoothing = drag_smoothing


# Keeps what the player sees under screen_point under it once the zoom settles. Seen from
# this rig's angle, the plane point under a screen point sits at the look-at point plus
# distance × an offset that depends only on the screen point. The point under it now comes
# from where the camera is, mid-ease or not; the new target puts it back under it.
func _zoom(factor: float, screen_point: Vector2) -> void:
	_glide_target = null
	_target_distance = clampf(_target_distance * factor, min_distance, max_distance)
	_position_smoothing = smoothing
	var offset: Variant = _plane_offset(screen_point)
	if offset == null:
		return
	var per_distance: Vector3 = offset
	var under_pointer := position + per_distance * distance
	_target_position = _clamp_to_bounds(under_pointer - per_distance * _target_distance)


# From the look-at point to the plane point under screen_point, per unit of distance, in
# the parent's space. Null with no camera, or when the ray doesn't head down to the plane.
func _plane_offset(screen_point: Vector2) -> Variant:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return null
	# The ray as seen from the camera, turned to this rig's angle, which is the shot's.
	var camera_ray := camera.global_basis.inverse() * camera.project_ray_normal(screen_point)
	var ray := basis * camera_ray
	if ray.y > -0.001:
		return null
	# The camera sits at basis.z per unit of distance, times the view scale, above the
	# look-at point; walk the ray down from there to the plane.
	var back := basis.z
	return (back - ray * (back.y / ray.y)) * get_view_scale()


func _on_pointer_lost() -> void:
	_pointer_inside = false


# The window never sees the button come up once it has lost focus.
func _on_focus_lost() -> void:
	_pointer_inside = false
	_dragging = false


func _clamp_to_bounds(point: Vector3) -> Vector3:
	var from := point - bounds_center
	if sideways_only:
		var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
		var along := clampf(from.dot(right), -bounds_radius, bounds_radius)
		return Vector3(bounds_center.x, point.y, bounds_center.z) + right * along
	var flat := Vector2(from.x, from.z).limit_length(bounds_radius)
	return Vector3(bounds_center.x + flat.x, point.y, bounds_center.z + flat.y)


func _place_shot() -> void:
	%Shot.position = Vector3(0.0, 0.0, distance * get_view_scale())
