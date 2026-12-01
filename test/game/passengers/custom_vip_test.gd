extends GdUnitTestSuite
## A hand-written VIP dresses a rolled one as they are written, gold whatever their race,
## and their glasses and outfit come back from a save.


func test_a_rolled_vip_becomes_the_one_written() -> void:
	var custom := CustomVip.new()
	custom.title = "Dame"
	custom.name = "Henna"
	custom.race = Race.Type.ORANGE
	custom.head = 1
	custom.eyes = 1
	custom.glasses_color = Color.RED
	custom.glasses_sides = PortraitWear.HEXAGON
	custom.outfit_color = Color.GREEN
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var vip := Passenger.new(Vip.TYPE, null, 60.0, 40.0, rng)
	vip.race = Race.Type.BLUE
	vip.look = AlienLook.random(rng, Race.Type.BLUE)

	custom.dress(vip, rng)

	assert_str(vip.name).is_equal("Dame Henna")
	assert_int(vip.race).is_equal(Race.Type.ORANGE)
	assert_object(vip.look.head).is_same(AlienLook.HEADS[Race.Type.ORANGE][1])
	assert_object(vip.look.eye_style).is_same(AlienLook.EYE_STYLES[1])
	assert_that(vip.look.glasses_color).is_equal(Color.RED)
	assert_int(vip.look.glasses_sides).is_equal(PortraitWear.HEXAGON)
	assert_that(vip.look.outfit_color).is_equal(Color.GREEN)
	assert_that(vip.look.skin_color).is_equal(Vip.SKIN)


func test_what_is_left_empty_stays_rolled() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var vip := Passenger.new(Vip.TYPE, null, 60.0, 40.0, rng)
	var rolled_name := vip.name
	var rolled_race := vip.race
	var rolled_head := vip.look.head

	CustomVip.new().dress(vip, rng)

	assert_str(vip.name).is_equal(rolled_name)
	assert_int(vip.race).is_equal(rolled_race)
	assert_object(vip.look.head).is_same(rolled_head)
	assert_float(vip.look.glasses_color.a).is_zero()


func test_glasses_and_outfit_come_back_from_a_save() -> void:
	var look := AlienLook.random(RandomNumberGenerator.new(), Race.Type.ORANGE)
	look.glasses_color = Color(0.62, 0.28, 0.3)
	look.glasses_sides = PortraitWear.HEXAGON
	look.outfit_color = Color(0.12, 0.34, 0.25)

	var saved := JSON.parse_string(JSON.stringify(look.to_save(Race.Type.ORANGE))) as Dictionary
	var back := AlienLook.from_save(saved, Race.Type.ORANGE)

	assert_str(back.glasses_color.to_html()).is_equal(look.glasses_color.to_html())
	assert_int(back.glasses_sides).is_equal(PortraitWear.HEXAGON)
	assert_str(back.outfit_color.to_html()).is_equal(look.outfit_color.to_html())


func test_a_look_without_glasses_saves_none() -> void:
	var look := AlienLook.random(RandomNumberGenerator.new(), Race.Type.BLUE)

	var back := AlienLook.from_save(look.to_save(Race.Type.BLUE), Race.Type.BLUE)

	assert_float(back.glasses_color.a).is_zero()
	assert_float(back.outfit_color.a).is_zero()
