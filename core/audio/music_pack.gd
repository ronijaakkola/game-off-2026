class_name MusicPack
extends Node
## Fetches the music pack: the tracks' files a web build leaves out of its main pack,
## so the page downloads them while the game already runs, not before it starts
## (docs/web-constraints.md, Export). Only a build exported with [constant FEATURE] has one,
## the web presets in export_presets.cfg; everywhere else every file is there from the start
## and this does nothing. A fetch that fails is tried again, for as long as the page lives.

## The export preset's custom feature that says the build has a music pack to fetch.
const FEATURE := &"music_pack"
## The pack's file, beside the page's own.
const FILE := "music.pck"
## Where the fetched pack is kept: in memory, as the main pack is. Not [code]user://[/code],
## which the browser would store.
const PATH := "/tmp/music.pck"
## Seconds before the first new try of a fetch that failed; each later one waits twice as
## long, up to [constant MAX_RETRY_SECONDS].
const RETRY_SECONDS := 2.0
const MAX_RETRY_SECONDS := 30.0
## The most the fetch takes in a frame, in bytes: enough for a fast connection, and under a
## millisecond to copy.
const CHUNK_BYTES := 1 << 20

var _request: HTTPRequest
var _retry_seconds := RETRY_SECONDS
# Called once the pack's files are there to load.
var _on_loaded: Callable


func _init(on_loaded: Callable) -> void:
	_on_loaded = on_loaded


func _ready() -> void:
	if not OS.has_feature(FEATURE) or not OS.has_feature("web"):
		return
	_request = HTTPRequest.new()
	_request.download_chunk_size = CHUNK_BYTES
	# The browser has already unpacked what the server packed.
	_request.accept_gzip = false
	_request.request_completed.connect(_on_request_completed)
	add_child(_request)
	_fetch()


func _fetch() -> void:
	var url: Variant = JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % FILE, true)
	if not url is String or _request.request(url as String) != OK:
		_retry()


func _on_request_completed(
	result: int, code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	var fetched := result == HTTPRequest.RESULT_SUCCESS and code == HTTPClient.RESPONSE_OK
	if not fetched or not _mount(body):
		_retry()
		return
	_request.queue_free()
	_on_loaded.call()


# Keeps the fetched pack as a file and adds its files to the game's. HTTPRequest can't write
# the file itself: it deletes one whose size isn't the response's Content-Length, which is
# every one a server sent packed, as itch.io does (http_request.cpp, cancel_request). A
# pack cut short doesn't load, since its list of files is at its end.
func _mount(pack: PackedByteArray) -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(pack)
	file.close()
	# The main pack's files stay as they are.
	return ProjectSettings.load_resource_pack(PATH, false)


func _retry() -> void:
	get_tree().create_timer(_retry_seconds).timeout.connect(_fetch)
	_retry_seconds = minf(_retry_seconds * 2.0, MAX_RETRY_SECONDS)
