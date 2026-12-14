extends GutTest
## Phase 11: UI & presentation (GDD §16): theme, placeholder sounds, icons,
## Collection screen, market animations. Hidden information never shown.


func test_every_placeholder_sound_is_generated() -> void:
	for name in Sfx.NAMES:
		var s := Sfx.stream_for(name)
		assert_not_null(s, String(name))
		assert_gt(s.data.size(), 100, "%s has audio" % name)
	assert_null(Sfx.stream_for(&"nope"))


func test_sound_toggle_is_saved_in_settings() -> void:
	var before: float = float(SaveManager.profile.settings.get("master_volume", 1.0))
	var menu: Control = load("res://scenes/menu/MainMenu.tscn").instantiate()
	add_child_autofree(menu)
	await wait_physics_frames(1)
	var button: Button = menu.find_child("SoundButton", true, false)
	assert_not_null(button)
	var was_on := Sfx.volume() > 0.0
	button.pressed.emit()
	assert_eq(Sfx.volume() > 0.0, not was_on)
	assert_string_contains(button.text, "off" if was_on else "on")
	SaveManager.profile.settings["master_volume"] = before
	SaveManager.save_profile()


func test_collection_shows_only_revealed_knowledge() -> void:
	var reg := Content.get_registry()
	var p := reg.new_profile()
	p.discovered_materials = ["quartz"]
	p.collection = {"real_quartz_cluster": 2}
	var materials := "\n".join(load("res://scenes/collection/collection_screen.gd").material_lines(reg, p))
	assert_string_contains(materials, "Discovered 1 of %d" % reg.materials.size())
	assert_string_contains(materials, reg.materials[&"quartz"].display_name)
	assert_false(materials.contains(reg.materials[&"resin"].display_name), "undiscovered stays hidden")
	assert_string_contains(materials, "???")
	var specimens := "\n".join(load("res://scenes/collection/collection_screen.gd").specimen_lines(reg, p))
	assert_string_contains(specimens, "× 2")
	var tools := "\n".join(load("res://scenes/collection/collection_screen.gd").tool_lines(reg, p))
	assert_string_contains(tools, "10 uses left")
	assert_string_contains(tools, "locked")


func test_menu_opens_the_collection_screen() -> void:
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(1)
	main.call("show_collection")
	await wait_physics_frames(1)
	var screen: Node = main.get("_screen")
	assert_eq(screen.name, &"CollectionScreen")
	assert_not_null(screen.find_child("Materials", true, false))
	assert_not_null(screen.find_child("Tool rack", true, false))


func test_tool_cards_have_icons_and_show_wear() -> void:
	var registry := Content.get_registry()
	var p := registry.new_profile()
	p.tool_stock["nail"] = 0
	var session := RunSession.new(registry, p, registry.get_run(&"flea_run"), 8)
	var screen: Control = load("res://scenes/market/MarketScreen.tscn").instantiate()
	screen.bind(session)
	add_child_autofree(screen)
	await wait_physics_frames(1)
	var cards: Dictionary = screen.get("_tool_cards")
	for id: StringName in cards:
		assert_eq(cards[id].get_children().filter(func(c: Node) -> bool: return c is ToolIcon).size(), 1, "%s has an icon" % id)
	assert_string_contains((cards[&"nail"] as Button).text, "WORN OUT")
	assert_string_contains((cards[&"screwdriver"] as Button).text, "10 uses left")


func test_specimen_drop_and_money_animations_settle() -> void:
	var registry := Content.get_registry()
	var p := registry.new_profile()
	var session := RunSession.new(registry, p, registry.get_run(&"flea_run"), 9)
	var screen: Control = load("res://scenes/market/MarketScreen.tscn").instantiate()
	screen.bind(session)
	add_child_autofree(screen)
	await wait_physics_frames(1)
	(screen.get("_sample_button") as Button).pressed.emit()
	var art: SpecimenArt = screen.get("_art")
	assert_lt(art.lift, 0.0, "starts above the table")
	session.buy_allowance()
	await wait_seconds(0.7)
	assert_almost_eq(art.lift, 0.0, 0.01, "landed")
	assert_eq((screen.get("_cash_label") as Label).text, "Cash $%d" % session.run.cash, "counter caught up")
	var text := ""
	for l in screen.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	assert_false(text.contains("Hidden"), "no hidden data on screen")
	for m: MaterialDefinition in registry.materials.values():
		assert_false(text.contains(m.display_name + "."), "material name not shown before the reveal")
