class_name PlaytesterStudio
extends SubViewport
## Where one row of the credits' playtesters stand for their photos: one viewport, a tile
## each, side by side, and each [PlaytesterCard] shows its tile, as a [CreatorStudio]'s
## cards do. A row each, since a bust and its food run off the bottom of a tile, into any
## tile under it. It renders only while its row shows ([method set_shown]).

## Pixels per tile: twice the size a card shows it at, so it stays sharp when the UI scales
## up in fullscreen.
const TILE := 140
## Pixels between tiles, so what reaches past one never shows in its neighbour.
const GUTTER := 48


## Stands a portrait for each of [param cards], side by side, and shows each card its tile.
func shoot(cards: Array[PlaytesterCard]) -> void:
	var pitch := TILE + GUTTER
	size = Vector2i(cards.size() * pitch, pitch)
	# World units per tile: a portrait is framed for a tile PortraitStudio.SLOT wide.
	var slot := PortraitStudio.SLOT * pitch / TILE
	(%Camera as Camera3D).size = slot
	for i: int in cards.size():
		var portrait := cards[i].playtester.new_portrait()
		%Portraits.add_child(portrait)
		PortraitStudio.frame(portrait)
		portrait.position.x += (i - (cards.size() - 1) / 2.0) * slot
		var photo := AtlasTexture.new()
		photo.atlas = get_texture()
		photo.region = Rect2(i * pitch + GUTTER / 2.0, GUTTER / 2.0, TILE, TILE)
		cards[i].show_photo(photo)


## Moves and renders the portraits while [param shown]. Hidden, they render once more, so
## their shaders compile before the photos first show, as a [CreatorStudio]'s do.
func set_shown(shown: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_ONCE
	(%Portraits as Node3D).process_mode = (
		Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	)
