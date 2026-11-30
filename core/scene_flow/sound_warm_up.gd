class_name SoundWarmUp
extends RefCounted
## Finds the sound effects a scene will play, so [SceneFlow] can decode them under its black
## card ([code]Audio.warm_up()[/code]). The web build decodes a clip whole the first time it
## plays, on the one thread: the bus's first park stalled a frame for about 20 ms as its 5 s
## sound decoded (docs/web-constraints.md, Audio).
##
## A scene's sounds are the clips its audio players hold, and those a node's script keeps
## in a variable, an array or a constant. Music isn't among them: a track is decoded as it
## starts, in the black of a jump, and a decoded clip is kept for as long as the page lives.

## The longest clip that counts as a sound effect, in seconds.
const MAX_SECONDS := 10.0
## The most audio one scene gets decoded, in seconds: about 23 MB of memory. A scene that
## holds more, as the mixer holds every clip, decodes the rest as it plays.
const MAX_TOTAL_SECONDS := 60.0


## The clips to decode for [param scene], each once, in the order its nodes come in.
static func find(scene: Node) -> Array[AudioStream]:
	var clips: Array[AudioStream] = []
	var seconds := 0.0
	# Not find_children(): a player made in code is often an internal child, which it skips.
	var nodes: Array[Node] = [scene]
	var next := 0
	while next < nodes.size():
		nodes.append_array(nodes[next].get_children(true))
		next += 1
	for node: Node in nodes:
		for value: Variant in _held_by(node):
			# A variable can hold an object that has been freed since.
			if not is_instance_valid(value) or not value is AudioStream:
				continue
			var clip := value as AudioStream
			var length := clip.get_length()
			if length <= 0.0 or length > MAX_SECONDS or clips.has(clip):
				continue
			if seconds + length > MAX_TOTAL_SECONDS:
				return clips
			seconds += length
			clips.append(clip)
	return clips


# What [param node] holds that could be a clip: its stream, when it is a player, and the
# objects, the arrays' items and the constants of its script.
static func _held_by(node: Node) -> Array[Variant]:
	var held: Array[Variant] = []
	if node is AudioStreamPlayer:
		held.append((node as AudioStreamPlayer).stream)
	elif node is AudioStreamPlayer2D:
		held.append((node as AudioStreamPlayer2D).stream)
	elif node is AudioStreamPlayer3D:
		held.append((node as AudioStreamPlayer3D).stream)
	var script := node.get_script() as Script
	if script == null:
		return held
	for property: Dictionary in script.get_script_property_list():
		var type: int = property["type"]
		if type != TYPE_OBJECT and type != TYPE_ARRAY:
			continue
		var value: Variant = node.get(StringName(str(property["name"])))
		if value is Array:
			held.append_array(value as Array)
		else:
			held.append(value)
	held.append_array(script.get_script_constant_map().values())
	return held
