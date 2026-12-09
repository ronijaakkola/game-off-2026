extends RefCounted
## The pointer, moved and pressed as the player would, onto a control a test names. A click
## at a control's middle lands on whatever is there: a hidden control keeps its last rect,
## so a press aimed at it goes to its neighbour, and the test passes for the wrong reason.
## These check what the pointer is on before anything is pressed, and log an error, which
## fails the test, naming both.
##
## [codeblock]
## const Pointer := preload("res://test/support/pointer.gd")
## await Pointer.click(runner, panel.find_child("AcceptButton") as Control)
## [/codeblock]


## Moves the pointer onto the middle of [param control], and fails the test unless it is
## on [param control] or a control inside it: as when it is hidden, covered by another,
## or laid out somewhere else.
static func move_onto(runner: GdUnitSceneRunner, control: Control) -> void:
	runner.set_mouse_position(control.get_global_rect().get_center())
	await runner.await_input_processed()
	var hovered := control.get_viewport().gui_get_hovered_control()
	if not control.is_visible_in_tree():
		push_error(
			"Pointer: %s is hidden, so the pointer is on %s" % [_name(control), _name(hovered)]
		)
	elif not hovered or (hovered != control and not control.is_ancestor_of(hovered)):
		push_error("Pointer: aimed at %s, but it is on %s" % [_name(control), _name(hovered)])


## Moves the pointer onto [param control] ([method move_onto]), then presses and lets go
## of the left button there.
static func click(runner: GdUnitSceneRunner, control: Control) -> void:
	await move_onto(runner, control)
	runner.simulate_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()


## Moves the pointer onto [param control] ([method move_onto]), then presses the left button
## there and holds it, as a hold-to-act key wants.
static func press(runner: GdUnitSceneRunner, control: Control) -> void:
	await move_onto(runner, control)
	runner.simulate_mouse_button_press(MOUSE_BUTTON_LEFT)
	await runner.await_input_processed()


static func _name(control: Control) -> String:
	return str(control.get_path()) if control else "nothing"
