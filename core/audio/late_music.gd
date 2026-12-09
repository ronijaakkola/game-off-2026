class_name LateMusic
extends Node
## Plays a music track by its path, which is how a level's track is asked for:
## [code]Audio.late_music.play(path, fade)[/code]. The itch.io build leaves the tracks of
## everything after Level 1 out of its pack, more than half of it, and holds them in a
## second pack beside it ([constant PACK_FILE], which [code]check.py export[/code] makes).
## This fetches that pack once the game is up and adds it to the game's files, so those
## tracks are there long before a player gets to them (docs/web-constraints.md, Export).
## So nothing holds such a track but this: a scene that named one as a resource wouldn't
## load until the pack had come.
##
## A track asked for before it has come plays as it comes, and a level's loading screen
## waits for it ([method is_awaited]). A build with one pack, as the editor and the preview
## build have, holds every track from the start, and each plays at once.
##
## A fetch that fails is tried again: [constant QUICK_TRIES] times soon, while a loading
## screen may be waiting on it, then every [constant SLOW_RETRY_SECONDS] for as long as the
## page lives. The game goes on without the tracks meanwhile.

## The pack's name, beside the page's own. [code]check.py export[/code] writes it.
const PACK_FILE := "index.music.pck"
## The export's feature that says its music is in two packs (export_presets.cfg).
const FEATURE := "late_music"
## Where the fetched pack is kept: in memory, outside [code]user://[/code], which the
## browser would store.
const FETCHED_PATH := "/tmp/" + PACK_FILE
## How many fetches in a row a loading screen waits through, and seconds between them.
const QUICK_TRIES := 3
const QUICK_RETRY_SECONDS := 2.0
## Seconds between the tries after those.
const SLOW_RETRY_SECONDS := 30.0
## A fetch that gets nothing for this long, in seconds, has failed.
const STALL_SECONDS := 20.0
## The most a frame takes of what has come, in bytes: at 60 frames a second, 30 MB a second.
const CHUNK_BYTES := 512 * 1024

# Audio.play_music(), which plays the tracks.
var _play: Callable
var _here := true
var _fetch: HTTPRequest
var _retry: Timer
var _tries := 0
var _fetched_bytes := 0
var _stalled_seconds := 0.0
# The tracks loaded so far, by path. Kept, so a track that plays again is the one already
# decoded (Audio.warm_up()).
var _tracks: Dictionary[String, AudioStream] = {}
# The track asked for whose files haven't come: its path, or empty, whether it plays as
# they come, and the fade it was asked with.
var _awaited := ""
var _awaited_plays := false
var _awaited_fade := 1.0


## [param play] plays a track, as [code]Audio.play_music(stream, fade)[/code] does.
func _init(play: Callable) -> void:
	_play = play


func _ready() -> void:
	set_process(false)
	if not OS.has_feature(FEATURE):
		return
	if not OS.has_feature("web"):
		# The exported pack run on a desktop, as check.py export boots it: its second pack
		# is a file beside it.
		ProjectSettings.load_resource_pack(PACK_FILE)
		return
	_here = false
	_retry = Timer.new()
	_retry.one_shot = true
	_retry.ignore_time_scale = true
	_retry.timeout.connect(_start_fetch)
	add_child(_retry)
	_start_fetch()


## Crossfades to the track at [param path] over [param fade] seconds, as
## [code]Audio.play_music()[/code] does. A track that hasn't come yet plays as it comes,
## unless another was asked for meanwhile, and the track playing plays on until then.
func play(path: String, fade := 1.0) -> void:
	var track := _get_track(path)
	if track:
		_play.call(track, fade)
		return
	_awaited = path
	_awaited_plays = true
	_awaited_fade = fade


## Says the track at [param path] plays next, so a loading screen shown before it does
## waits for one that hasn't come yet ([method is_awaited]).
func expect(path: String) -> void:
	if _get_track(path) == null:
		_awaited = path
		_awaited_plays = false


## Whether a track asked for hasn't come yet and is still on its way. [SceneFlow] holds a
## level's loading screen while it is, so the track starts with the level and decodes under
## the screen. False once the fetch has failed [constant QUICK_TRIES] times in a row: the
## level then starts without its music, which plays if it comes after all.
func is_awaited() -> bool:
	return not _awaited.is_empty() and not _here and _tries < QUICK_TRIES


## Drops the track waited for: another was asked for, or the music was stopped.
func forget() -> void:
	_awaited = ""


func _process(delta: float) -> void:
	var fetched := _fetch.get_downloaded_bytes()
	_stalled_seconds = 0.0 if fetched != _fetched_bytes else _stalled_seconds + delta
	_fetched_bytes = fetched
	if _stalled_seconds >= STALL_SECONDS:
		_fetch.cancel_request()
		_fail()


# The track at [param path], or null while its files haven't come.
func _get_track(path: String) -> AudioStream:
	if not _tracks.has(path):
		if not _is_whole(path):
			return null
		_tracks[path] = load(path) as AudioStream
	return _tracks[path]


# Whether the file at [param path] and every file it uses are among the game's files. The
# first pack's list of ids leaves out the files it doesn't hold, and a file named by an id
# the engine can't place loads with a warning, so each id is added on the way.
func _is_whole(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	for dependency: String in ResourceLoader.get_dependencies(path):
		# Named by its path alone, or as id::type::path.
		var file := dependency.get_slice("::", 2) if dependency.contains("::") else dependency
		if not _is_whole(file):
			return false
		var id := ResourceUID.text_to_id(dependency.get_slice("::", 0))
		if id != ResourceUID.INVALID_ID and not ResourceUID.has_id(id):
			ResourceUID.add_id(id, file)
	return true


func _start_fetch() -> void:
	if _fetch == null:
		_fetch = HTTPRequest.new()
		# The browser has unpacked what the server sent packed, as itch.io sends it, and
		# the engine would try to unpack it again and fail.
		_fetch.accept_gzip = false
		_fetch.download_chunk_size = CHUNK_BYTES
		_fetch.request_completed.connect(_on_fetch_completed)
		add_child(_fetch)
	# The engine asks for a whole address, and the page knows its own.
	var url := str(JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % PACK_FILE))
	_fetched_bytes = 0
	_stalled_seconds = 0.0
	if _fetch.request(url) == OK:
		set_process(true)
	else:
		_fail()


func _on_fetch_completed(
	result: int, code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	set_process(false)
	var fetched := result == HTTPRequest.RESULT_SUCCESS and code == HTTPClient.RESPONSE_OK
	if not fetched or not _add_pack(body):
		_fail()
		return
	_fetch.queue_free()
	_fetch = null
	_arrive()


# The pack is among the game's files: the track waited for plays.
func _arrive() -> void:
	_here = true
	var path := _awaited
	_awaited = ""
	if _awaited_plays and not path.is_empty():
		play(path, _awaited_fade)


# Adds the pack, as fetched, to the game's files. It is written out by hand: on the web the
# engine deletes a file it downloads itself (HTTPRequest.download_file) as the download
# ends, whenever the reply didn't say how long it was.
func _add_pack(pack: PackedByteArray) -> bool:
	var file := FileAccess.open(FETCHED_PATH, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_buffer(pack)
	file.close()
	return stored and ProjectSettings.load_resource_pack(FETCHED_PATH)


func _fail() -> void:
	set_process(false)
	_tries += 1
	_retry.start(QUICK_RETRY_SECONDS if _tries < QUICK_TRIES else SLOW_RETRY_SECONDS)
