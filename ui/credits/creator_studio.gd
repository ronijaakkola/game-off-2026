class_name CreatorStudio
extends SubViewport
## Where the game's makers' portraits stand for their photos: one viewport, a tile each, and
## each [CreatorCard] shows its tile, as a [PortraitStudio]'s photos do. Henna stands with
## them too, squeezing into Sami's photo now and then. A tap on a photo is answered in its
## alien's voice ([CreatorReply]). The credits screen and the end screen's
## credits each have one, which renders only while they show it ([method set_shown]).

## Pixels per tile: twice the size the credits screen's cards show it at, so it stays sharp
## when the UI scales up in fullscreen.
const TILE := 352
## Pixels between tiles, so what reaches past one never shows in its neighbour.
const GUTTER := 96

var _guest: CreatorGuest
var _replies: Array[CreatorReply] = []


## Stands a portrait for each of [param cards], side by side, and shows each card its tile.
func shoot(cards: Array[CreatorCard]) -> void:
	var pitch := TILE + GUTTER
	size = Vector2i(cards.size() * pitch, pitch)
	# World units per tile: a portrait is framed for a tile PortraitStudio.SLOT wide.
	var slot := PortraitStudio.SLOT * pitch / TILE
	(%Camera as Camera3D).size = slot
	for i: int in cards.size():
		var card := cards[i]
		var portrait := CreatorPortrait.new_portrait(card.creator)
		%Portraits.add_child(portrait)
		CreatorPortrait.frame(portrait, card.creator)
		CreatorPortrait.dress(portrait, card.creator)
		portrait.position.x += (i - (cards.size() - 1) / 2.0) * slot
		var photo := AtlasTexture.new()
		photo.atlas = get_texture()
		photo.region = Rect2(i * pitch + GUTTER / 2.0, GUTTER / 2.0, TILE, TILE)
		card.show_photo(photo)
		var race := CreatorPortrait.RACES[card.creator]
		var reply := _add_reply(portrait, race, CreatorReply.PITCHES[card.creator])
		if card.creator == CreatorPortrait.Creator.SAMI:
			_add_guest(portrait, reply, card)
		else:
			card.photo_tapped.connect(func(_across: float) -> void: reply.answer())


## Moves and renders the portraits while [param shown]. Hidden, they render once more: the
## frame a screen shows for as its menu loads ([method MenuScreen._warm_up]) is over before
## the viewport has drawn, so that last render is where the portraits' shaders compile, and
## not in the first frame the photos show, which stalled the transition. Each showing starts
## with Sami alone and everyone quiet.
func set_shown(shown: bool) -> void:
	if not shown:
		if _guest:
			_guest.leave()
		for reply: CreatorReply in _replies:
			reply.reset()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_ONCE
	(%Portraits as Node3D).process_mode = (
		Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	)


# How [param portrait] answers a tap: in [param race]'s voice at [param pitch].
func _add_reply(portrait: AlienPortrait, race: Race.Type, pitch: float) -> CreatorReply:
	var reply := CreatorReply.new()
	%Portraits.add_child(reply)
	reply.setup(portrait, race, pitch)
	_replies.append(reply)
	return reply


# Henna, who squeezes into [param host]'s photo now and then, her name showing on
# [param card] while she does. A tap there is answered by whoever it is on. She stands
# with the portraits, so she waits while they do.
func _add_guest(host: AlienPortrait, host_reply: CreatorReply, card: CreatorCard) -> void:
	var portrait := CreatorPortrait.new_portrait(CreatorPortrait.Creator.SAMI)
	%Portraits.add_child(portrait)
	CreatorPortrait.frame(portrait, CreatorPortrait.Creator.SAMI)
	CreatorPortrait.dress_guest(portrait)
	var race := CreatorPortrait.RACES[CreatorPortrait.Creator.SAMI]
	var reply := _add_reply(portrait, race, CreatorReply.GUEST_PITCH)
	_guest = CreatorGuest.new()
	_guest.name = "Guest"
	%Portraits.add_child(_guest)
	_guest.moved.connect(card.show_guest)
	_guest.mood_changed.connect(
		func(joy: float) -> void:
			host_reply.resting_joy = joy
			reply.resting_joy = joy
	)
	_guest.setup(host, portrait)
	card.photo_tapped.connect(
		func(across: float) -> void:
			var tapped := reply if _guest.is_guest_at(across) else host_reply
			_guest.linger()
			tapped.answer()
	)
