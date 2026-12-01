class_name GalacticTransmission
extends VBoxContainer
## The galactic transmission: one short update from the team in the main menu's bottom
## right corner, with a title, when it was posted and a sentence or two. The team writes it
## in the Talo dashboard's live config ([constant TITLE_KEY], [constant DATE_KEY],
## [constant MESSAGE_KEY]; docs/online.md), so it changes without a new build. With no
## title or no message, as while offline, nothing shows. It is one of the main menu's
## rows, so it leaves and comes back with them; what it says fades in by itself as it
## arrives.

## The live config's keys. The date is shown as written, such as "30 Nov".
const TITLE_KEY := "transmission_title"
const DATE_KEY := "transmission_date"
const MESSAGE_KEY := "transmission_message"
const FADE_SECONDS := 0.3

var _fade: Tween


func _ready() -> void:
	Events.online_config_loaded.connect(_show_config)
	_show_config()


## Shows [param title] with [param date] and [param message] under the name, or nothing
## when the title or the message is empty.
func show_message(title: String, date: String, message: String) -> void:
	var lines := %Lines as Control
	var was_shown := lines.visible
	(%Title as Label).text = title.strip_edges()
	(%Date as Label).text = date.strip_edges()
	(%Message as Label).text = message.strip_edges()
	lines.visible = (
		not (%Title as Label).text.is_empty() and not (%Message as Label).text.is_empty()
	)
	if lines.visible and not was_shown:
		if _fade:
			_fade.kill()
		lines.modulate.a = 0.0
		_fade = create_tween()
		_fade.tween_property(lines, ^"modulate:a", 1.0, FADE_SECONDS)


func _show_config() -> void:
	show_message(
		Online.get_config(TITLE_KEY), Online.get_config(DATE_KEY), Online.get_config(MESSAGE_KEY)
	)
