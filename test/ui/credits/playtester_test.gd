extends GdUnitTestSuite
## The credits' playtesters: who gets which portrait.

const NAMES: Array[String] = [
	"Ada", "Ben", "Cleo", "Dov", "Eli", "Fay", "Gus", "Hal", "Ida", "Jon", "Kai", "Liv"
]


func test_twelve_names_all_look_different() -> void:
	var looks := {}
	for tester: Playtester in Playtester.cast(NAMES):
		looks[_look(tester)] = true
	assert_int(looks.size()).is_equal(12)


func test_a_name_keeps_its_portrait_wherever_it_stands_in_the_list() -> void:
	var reversed := NAMES.duplicate()
	reversed.reverse()
	var first := _by_name(Playtester.cast(NAMES))
	var second := _by_name(Playtester.cast(reversed))
	for tester_name: String in NAMES:
		assert_str(_whole(second[tester_name])).is_equal(_whole(first[tester_name]))


func test_two_of_a_name_get_a_portrait_each() -> void:
	var twins: Array[String] = ["Ada", "Ada"]
	var testers := Playtester.cast(twins)
	assert_str(_look(testers[0])).is_not_equal(_look(testers[1]))


func test_nobody_is_angry_or_watches_anything() -> void:
	var names: Array[String] = []
	for i: int in 60:
		names.append("Tester %d" % i)
	var actions := {}
	for tester: Playtester in Playtester.cast(names):
		var portrait := auto_free(tester.new_portrait()) as AlienPortrait
		actions[portrait.action] = true
		assert_float(portrait.anger).is_equal(0.0)
	assert_bool(actions.has(Need.Action.WATCH)).is_false()
	# Sixty of them do all there is to do.
	assert_bool(actions.has(Need.Action.EAT) and actions.has(Need.Action.DRINK)).is_true()


func _by_name(testers: Array[Playtester]) -> Dictionary:
	var named := {}
	for tester: Playtester in testers:
		named[tester.display_name] = tester
	return named


# The alien a playtester is: race, head and eyes.
func _look(tester: Playtester) -> String:
	return "%d %s" % [tester.race, tester.look.to_save(tester.race)]


# Everything their portrait shows.
func _whole(tester: Playtester) -> String:
	return (
		"%s %d %s %.3f %.3f"
		% [_look(tester), tester.doing, tester.content, tester.tilt, tester.backdrop_seed]
	)
