extends MenuScreen
## The credits screen: the people who made the game, each a card with their portrait
## ([CreatorCard]). The main menu opens it over itself ([MenuScreen]). The portraits stand
## in a [CreatorStudio], which renders only while the screen shows.


func _ready() -> void:
	super._ready()
	var cards: Array[CreatorCard] = []
	for card: CreatorCard in %Cards.get_children():
		cards.append(card)
	(%Studio as CreatorStudio).shoot(cards)
	visibility_changed.connect(_render_while_shown)
	_render_while_shown()


func _render_while_shown() -> void:
	(%Studio as CreatorStudio).set_shown(is_visible_in_tree())
