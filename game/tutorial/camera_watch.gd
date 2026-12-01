class_name CameraWatch
extends RefCounted
## Whether the player has tried both ways of moving the camera since it started watching:
## panned it [constant PAN] units in all, a few frames of panning or a short drag, and
## zoomed it by [constant ZOOM] of its distance, a small scroll on a trackpad.
## [method is_tried] adds up the way panned, so it is called every frame, and ticks each
## way off on the guide card as it is tried: its first task for panning, its second for
## zooming.

## How far the look-at point must have travelled, in the rig's parent's space.
const PAN := 2.0
## How much of its distance the zoom must have changed by.
const ZOOM := 0.02

var _rig: CameraRig
var _card: GuideCard
var _last_position: Vector3
var _panned := 0.0
var _from_distance: float
var _zoomed := false


func _init(rig: CameraRig, card: GuideCard) -> void:
	_rig = rig
	_card = card
	_last_position = rig.position
	_from_distance = rig.distance


func is_tried() -> bool:
	_panned += _rig.position.distance_to(_last_position)
	_last_position = _rig.position
	_zoomed = _zoomed or absf(_rig.distance / _from_distance - 1.0) >= ZOOM
	if _panned >= PAN:
		_card.set_task_done(0)
	if _zoomed:
		_card.set_task_done(1)
	return _panned >= PAN and _zoomed
