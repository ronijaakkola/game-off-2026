extends CanvasLayer
## The run clock, in the top right corner under the frame rate, over every scene, while
## the debug panel's Toggle run clock has it on, for timing how long a run takes. It counts
## real time, pauses and transmissions included, from [method start], and stops for good
## when the scene that started it leaves the tree, as to the main menu, or the player makes
## the last choice. A stopped clock keeps showing the time it stopped at, until the next
## [method start].

const NOT_STARTED := "Run --:--"

# Ticks in msec as the clock started, or -1 before it has.
var _started_msec := -1
# Ticks in msec as the clock stopped, or -1 while it runs.
var _stopped_msec := -1
# The scene that started the clock: it stops as that scene leaves the tree.
var _scene: Node


func _ready() -> void:
	visible = false
	DebugPanel.add_button("Toggle run clock", _debug_toggle_run_clock, self)
	DebugPanel.add_button("Reset run clock", _debug_reset_run_clock, self)
	Events.ending_chosen.connect(stop.unbind(1))


func _process(_delta: float) -> void:
	if visible:
		var label := %Label as Label
		label.text = NOT_STARTED if _started_msec < 0 else "Run " + _format(get_seconds())
		# A Control only grows to fit, so squeeze it to nothing and let it grow back left
		# to the text, or its backing stays as wide as the longest text it ever held.
		label.offset_left = label.offset_right


## Starts the clock from zero, running until [param scene] leaves the tree or [method stop].
func start(scene: Node) -> void:
	if _scene and _scene.tree_exiting.is_connected(stop):
		_scene.tree_exiting.disconnect(stop)
	_scene = scene
	_scene.tree_exiting.connect(stop, CONNECT_ONE_SHOT)
	_started_msec = Time.get_ticks_msec()
	_stopped_msec = -1


## Stops the clock where it is; it shows that time until the next [method start].
func stop() -> void:
	if _started_msec >= 0 and _stopped_msec < 0:
		_stopped_msec = Time.get_ticks_msec()


## Seconds on the clock: 0 before it has started.
func get_seconds() -> float:
	if _started_msec < 0:
		return 0.0
	var until := _stopped_msec if _stopped_msec >= 0 else Time.get_ticks_msec()
	return (until - _started_msec) / 1000.0


# [param seconds] as m:ss, or h:mm:ss from an hour.
func _format(seconds: float) -> String:
	var whole := int(seconds)
	if whole >= 3600:
		return "%d:%02d:%02d" % [whole / 3600, whole / 60 % 60, whole % 60]
	return "%d:%02d" % [whole / 60, whole % 60]


func _debug_toggle_run_clock() -> void:
	visible = not visible


# Back to zero and running, a stopped clock too, until the scene that started it leaves,
# if it is still there, or the last choice.
func _debug_reset_run_clock() -> void:
	_started_msec = Time.get_ticks_msec()
	_stopped_msec = -1
