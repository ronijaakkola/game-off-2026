extends GdUnitTestSuite
## A VIP's call line comes from their title: every title has one, and each names where they
## wait and their stops.


func test_every_vip_title_has_its_own_line() -> void:
	for title: String in Vip.TYPE.titles:
		(
			assert_str(VipTourQuest.get_title_line(title))
			. override_failure_message("%s has no line" % title)
			. is_not_empty()
		)


func test_every_line_names_where_they_wait_and_their_stops() -> void:
	var lines: Array[String] = VipTourQuest.LINES.duplicate()
	lines.append_array(VipTourQuest.TITLE_LINES.values())
	for line: String in lines:
		var filled := line.format({"pick_up": "Giant", "stops": "Ember and Moon"})
		assert_str(filled).contains("Giant").contains("Ember and Moon").not_contains("{")


func test_a_title_with_no_line_has_none() -> void:
	assert_str(VipTourQuest.get_title_line("Captain")).is_empty()
