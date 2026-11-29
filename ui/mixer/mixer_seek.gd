class_name MixerSeek
extends HBoxContainer
## The mixer's place in the track playing: its name, a bar to move through it, and the time.
## A drag moves the track as it is let go. With no music the bar is off.

var _dragging := false


func _process(_delta: float) -> void:
	var track := Audio.get_music()
	var bar := %SeekSlider as HSlider
	bar.editable = track != null
	var length := track.get_length() if track else 0.0
	(%TrackLabel as Label).text = track.resource_path.get_file() if track else "No music"
	if not is_equal_approx(bar.max_value, maxf(length, 1.0)):
		bar.max_value = maxf(length, 1.0)
	if not _dragging:
		bar.set_value_no_signal(Audio.get_music_time())
	var at := bar.value if track else 0.0
	(%TimeLabel as Label).text = "%s / %s" % [time_text(at), time_text(length)]


## [param seconds] as minutes and seconds, such as 1:05.
static func time_text(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


func _on_seek_slider_drag_started() -> void:
	_dragging = true


func _on_seek_slider_drag_ended(_value_changed: bool) -> void:
	_dragging = false
	# Even where the bar didn't move: the track has played on since the drag started.
	Audio.seek_music((%SeekSlider as HSlider).value)


# The wheel moves the bar with no drag.
func _on_seek_slider_value_changed(value: float) -> void:
	if not _dragging:
		Audio.seek_music(value)
