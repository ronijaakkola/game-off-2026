extends Label
## Which build this is, for a tester to name in a report: a release's version, "v1.0.0-rc.1",
## or any other export's commit, "Commit a1b2c3d". The export writes it into
## [constant BUILD_LABEL] (`check.py export`), so the editor has none and the label stays
## hidden there. It also says, as the scene opens, when the build sends dev data and
## when Online's developer mode is on.

const BUILD_LABEL := "res://ui/main_menu/build_label.txt"


func _ready() -> void:
	visible = FileAccess.file_exists(BUILD_LABEL)
	if visible:
		text = FileAccess.get_file_as_string(BUILD_LABEL).strip_edges()
		if Online.is_enabled() and Online.is_dev_data():
			text += " (Dev data)"
		if Online.is_developer_mode():
			text += " (Developer mode, online off)"
