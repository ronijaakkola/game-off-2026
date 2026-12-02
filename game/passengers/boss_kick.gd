class_name BossKick
extends RefCounted
## Whether The Boss's card still offers the kick ([PassengerPanel]). The Boss refuses it: the
## first try is refused, they stay on, and the kick isn't offered again. [BossRemarks] owns
## it and saves it the moment the kick is refused, not once The Boss has said so.

## The player tried to kick The Boss off, the first time.
signal refused

var _refused := false


## Whether the card offers the kick: until the player has tried it.
func is_offered() -> bool:
	return not _refused


## The player tries to kick The Boss off, who stays on. The first time it is refused
## ([signal refused]); false, and nothing happens, once it has been.
func refuse() -> bool:
	if _refused:
		return false
	_refused = true
	refused.emit()
	return true


## Whether it was refused, for a save game.
func to_save() -> bool:
	return _refused


## Puts back what [method to_save] gave.
func load_save(was_refused: bool) -> void:
	_refused = was_refused
