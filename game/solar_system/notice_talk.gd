class_name NoticeTalk
extends Node
## Has a notice's caller say its line as a [TransmissionPanel]'s caller does, but while the
## game plays on: the line types out at a speaking pace ([TalkPace]) with blips in the
## caller's [Voice], and their photo bobs while they talk. Under Reduce motion the line shows
## at once, in silence.

## The caller talks once the card has risen in, after this many seconds.
const DELAY := 0.3

var _voice := VoiceSpeaker.new()
var _typing: Tween
var _label: RichTextLabel
var _photo: CallerPhoto


func _ready() -> void:
	add_child(_voice)


## Types [param label]'s text out in [param caller]'s voice, bobbing [param photo] while they
## talk, then calls [param done].
func start(label: RichTextLabel, photo: CallerPhoto, caller: Transmission, done: Callable) -> void:
	_label = label
	_photo = photo
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	if Settings.reduce_motion:
		label.visible_characters = -1
		done.call()
		return
	label.visible_characters = 0
	_voice.begin(caller.race, caller.caller_name)
	_typing = create_tween()
	_typing.tween_interval(DELAY)
	var text := label.get_parsed_text()
	for i: int in text.length():
		var wait := TalkPace.wait_after(text[i])
		_typing.tween_callback(_say.bind(i + 1, wait < TransmissionPanel.QUIET_SECONDS))
		var jitter := randf_range(
			1.0 - TransmissionPanel.PACE_JITTER, 1.0 + TransmissionPanel.PACE_JITTER
		)
		_typing.tween_interval(wait * jitter / _voice.get_typing_speed())
	_typing.tween_callback(_finish.bind(done))


## Holds the line where it is, or with [param held] off, carries on.
func hold(held: bool) -> void:
	if not _typing or not _typing.is_valid():
		return
	if held:
		_typing.pause()
		_voice.stop()
		_photo.talking = false
	else:
		_typing.play()


## Stops talking mid-line, as the notice leaves.
func stop() -> void:
	if _typing:
		_typing.kill()
	_voice.stop()
	if _photo:
		_photo.talking = false


# Shows the first [param letters] letters, talking unless a pause comes next.
func _say(letters: int, talking: bool) -> void:
	_label.visible_characters = letters
	_photo.talking = talking
	_voice.letter(_label.get_parsed_text(), letters - 1)


func _finish(done: Callable) -> void:
	_photo.talking = false
	_label.visible_characters = -1
	done.call()
