extends CanvasLayer
## The frame rate, in the top right corner over every scene, while the debug panel's Toggle
## FPS has it on, for the visit. It shows at once, paused or not. Beside it, only while one
## is changed, what the debug panel's rendering switches have turned off or changed.


func _ready() -> void:
	visible = false
	DebugPanel.add_button("Toggle FPS", _debug_toggle_fps, self)


func _process(_delta: float) -> void:
	if visible:
		var switches := (%RenderDiagnostics as RenderDiagnostics).describe()
		var label := %Label as Label
		label.text = "%d FPS" % Engine.get_frames_per_second()
		if not switches.is_empty():
			label.text += " · " + switches
		# A Control only grows to fit, so squeeze it to nothing and let it grow back left
		# to the text, or its backing stays as wide as the longest text it ever held.
		label.offset_left = label.offset_right


func _debug_toggle_fps() -> void:
	visible = not visible
