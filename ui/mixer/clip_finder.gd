class_name ClipFinder
extends RefCounted
## Finds the sound clips in the project for the mixer, so a clip added later is in it with no
## code to change. The alien voices' clips are left out: the mixer sets a race's voice
## level, not each clip's. A [SplitTrack] is one track, its resource: its parts are left out.

const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
## The folder whose resources are tracks too, each a [SplitTrack].
const TRACK_FOLDER := "ui/audio/"
## Folders whose clips are not sounds of their own, as paths from the project root.
const SKIPPED: Array[String] = [
	"addons/",
	"build/",
	"docs/",
	"test/",
	"tools/",
	"game/transmissions/voice/",
	"game/bus/charge_stretched/",
	"game/bus/honk_tail/",
	"ui/audio/bgm1/",
	"ui/audio/bgm2/",
	"ui/audio/bgm3/",
	"ui/audio/bgm4/",
	"ui/audio/ending/",
]
## A clip at least this long, in seconds, is a music track, not a sound effect.
const TRACK_SECONDS := 30.0


## Every clip's path from the project root, in order.
static func find() -> PackedStringArray:
	var found := PackedStringArray()
	_scan("", found)
	found.sort()
	return found


## Whether [param stream] is a music track: a [SplitTrack], or a clip long enough to be one.
static func is_track(stream: AudioStream) -> bool:
	return stream is SplitTrack or stream.get_length() >= TRACK_SECONDS


## Whether [param stream] loops by its import, so playing it has to be stopped.
static func loops(stream: AudioStream) -> bool:
	if stream is AudioStreamOggVorbis:
		return (stream as AudioStreamOggVorbis).loop
	if stream is AudioStreamMP3:
		return (stream as AudioStreamMP3).loop
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return false


static func _scan(folder: String, found: PackedStringArray) -> void:
	for entry: String in ResourceLoader.list_directory("res://" + folder):
		var path := folder + entry
		if entry.begins_with("."):
			continue
		if entry.ends_with("/"):
			if not SKIPPED.has(path):
				_scan(path, found)
		elif (
			entry.get_extension() in EXTENSIONS
			or (folder == TRACK_FOLDER and entry.get_extension() == "tres")
		):
			found.append(path)
