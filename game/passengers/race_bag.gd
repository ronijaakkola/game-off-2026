class_name RaceBag
extends RefCounted
## The races new passengers are dealt: from a bag that holds [constant COPIES] of each,
## shuffled, so no race stays away for long, or one asked for with [method deal_next],
## first.

## How many of each race go into the bag.
const COPIES := 2

var _rng: RandomNumberGenerator
var _bag: Array[Race.Type] = []
# Races to deal before the bag's, first first.
var _next: Array[Race.Type] = []


## Deals with [param rng], so a seeded run deals the same races.
func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


## Makes the next race dealt [param race], in place of one from the bag, which stays whole.
func deal_next(race: Race.Type) -> void:
	_next.append(race)


## The next race: one asked for with [method deal_next], or else the next from the bag,
## which fills and shuffles again once empty.
func deal() -> Race.Type:
	if not _next.is_empty():
		return _next.pop_front()
	if _bag.is_empty():
		for value: int in Race.Type.values():
			for i: int in COPIES:
				_bag.insert(_rng.randi_range(0, _bag.size()), value as Race.Type)
	return _bag.pop_back()
