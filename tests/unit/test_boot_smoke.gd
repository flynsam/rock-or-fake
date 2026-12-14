extends GutTest
## Smoke test: autoloads are up and the main scene boots into the debug scene.


func test_autoloads_loaded_valid_content() -> void:
	assert_true(Content.is_valid(), "\n".join(Content.errors))
	assert_not_null(SaveManager.profile)
	assert_eq(GameManager.app_state, GameManager.AppState.MENU)


func test_default_profile_owns_exactly_the_starting_tools() -> void:
	var p := SaveManager.make_default_profile()
	var expected: Array[String] = ["blade", "hammer", "nail", "screwdriver"]
	assert_eq(p.owned_tools, expected)
	assert_eq(p.unlocked_markets, ["flea_market"] as Array[String])


func test_main_scene_boots_into_menu() -> void:
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)
	assert_eq(main.get_child_count(), 1)
	assert_eq(main.get_child(0).name, &"MainMenu")


func test_debug_scene_generates_without_showing_hidden_data() -> void:
	var scene: Node = load("res://scenes/debug/DebugScene.tscn").instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(1)
	scene.call("_show_generated", false)
	var text: String = scene.get("_specimen_label").text
	assert_string_contains(text, "Condition: 100%")
	assert_false(text.contains("DEVELOPER: hidden data"), "hidden data stays off by default")
	scene.call("_show_generated", true)
	text = scene.get("_specimen_label").text
	assert_string_contains(text, "State: LISTED")


func test_debug_scene_can_examine_with_a_starting_tool() -> void:
	var scene: Node = load("res://scenes/debug/DebugScene.tscn").instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(1)
	scene.call("_show_generated", false)
	scene.call("_on_examine", &"screwdriver")
	var text: String = scene.get("_specimen_label").text
	assert_string_contains(text, "Clues:")
	assert_false(text.contains("Hidden P(REAL)"), "probability stays hidden by default")
	var toggle: CheckBox = scene.get("_hidden_toggle")
	if toggle != null:
		toggle.button_pressed = true
		text = scene.get("_specimen_label").text
		assert_string_contains(text, "Hidden P(REAL)")
		assert_string_contains(text, "top materials")
	var run: RunState = scene.get("_run")
	assert_eq(run.cash, 100, "D16: using a tool costs no cash")
	assert_eq(run.allowance, 19)


func test_debug_scene_classifies_without_touching_real_profile() -> void:
	var before := SaveCodec.to_json(SaveManager.profile)
	var scene: Node = load("res://scenes/debug/DebugScene.tscn").instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(1)
	scene.call("_show_generated", false)
	scene.call("_on_classify", GameEnums.Classification.ROCK)
	var text: String = scene.get("_reveal_label").text
	assert_string_contains(text, "it was")
	assert_string_contains(text, "Research")
	scene.call("_on_classify", GameEnums.Classification.ROCK)
	assert_string_contains(scene.get("_reveal_label").text, "already_classified")
	assert_eq(SaveCodec.to_json(SaveManager.profile), before, "real profile untouched")


func test_market_screen_plays_a_whole_market_without_debug_controls() -> void:
	var registry := Content.get_registry()
	var p := registry.new_profile()
	var session := RunSession.new(registry, p, registry.get_run(&"flea_run"), 123)
	var screen: Control = load("res://scenes/market/MarketScreen.tscn").instantiate()
	screen.bind(session)
	add_child_autofree(screen)
	await wait_physics_frames(1)
	var sample_button: Button = screen.get("_sample_button")
	var rock_button: Button = screen.get("_rock_button")
	assert_true(rock_button.disabled, "decision disabled with an empty table")
	var guard := 0
	while not session.is_over() and guard < 80:
		guard += 1
		if not sample_button.disabled:
			sample_button.pressed.emit()
		else:
			await wait_physics_frames(1)
			var bought := false
			for card in (screen.get("_auction_list") as VBoxContainer).get_children():
				var buy := card.find_child("Buy", true, false) as Button
				if buy != null and not buy.disabled:
					buy.pressed.emit()
					bought = true
					break
			if not bought:
				# Out of samples and affordable lots: close up (buying time could only delay it).
				session.close_market()
				break
		assert_false(rock_button.disabled)
		screen.call("_on_tool_selected", &"screwdriver")
		var use_button: Button = screen.get("_use_tool_button")
		if use_button.disabled and session.run.uses_left(&"screwdriver") <= 0:
			var copy_button: Button = screen.get("_buy_copy_button")
			assert_true(copy_button.visible)
			if not copy_button.disabled:
				copy_button.pressed.emit()
		if not use_button.disabled:
			use_button.pressed.emit()
			assert_gt((screen.get("_clue_box") as VBoxContainer).get_child_count(), 0, "clue card shown")
		rock_button.pressed.emit()
		assert_true((screen.get("_reveal_panel") as Control).visible, "reveal shown")
		screen.call("_close_overlays")
	assert_true(session.is_over())
	assert_true((screen.get("_summary_panel") as Control).visible, "summary shown at the end")
	var next_button: Button = screen.get("_next_stage_button")
	assert_eq(next_button.visible, session.summary.succeeded(), "next market offered only after a cleared stage")
	if session.summary.succeeded():
		assert_true(next_button.disabled, "pick a perk first")
		var perk_buttons := (screen.get("_perk_row") as HBoxContainer).get_children()
		assert_eq(perk_buttons.size(), 3, "three perks offered")
		(perk_buttons[0] as Button).pressed.emit()
		assert_eq(session.run.perk_ids.size(), 1)
		assert_false(next_button.disabled)
		next_button.pressed.emit()
		assert_eq(session.stage_number(), 2)
		assert_false((screen.get("_summary_panel") as Control).visible)
		assert_string_contains((screen.get("_profit_label") as Label).text, "Run profit $%d / $600" % session.run_profit())
	else:
		assert_true(session.is_run_over())


func test_workshop_screen_buys_an_upgrade_on_a_scratch_profile() -> void:
	var registry := Content.get_registry()
	var p := registry.new_profile()
	p.research_points = 9
	var real_research := SaveManager.profile.research_points
	var screen: Control = load("res://scenes/workshop/WorkshopScreen.tscn").instantiate()
	screen.profile = p
	add_child_autofree(screen)
	await wait_physics_frames(1)
	screen.call("_select", &"nail")
	await wait_physics_frames(1)
	var buy: Button = screen.find_child("Buy_nail_mastery", true, false)
	assert_not_null(buy)
	assert_false(buy.disabled)
	buy.pressed.emit()
	assert_eq(p.tool_level("nail", "nail_mastery"), 1)
	assert_eq(p.research_points, 1)
	await wait_physics_frames(1)
	var again: Button = screen.find_child("Buy_nail_mastery", true, false)
	assert_true(again.disabled, "can't afford level 2 (13 research)")
	var unlock: Button = screen.find_child("Unlock_magnifier", true, false)
	assert_not_null(unlock)
	assert_true(unlock.disabled, "magnifier needs 30 research")
	assert_eq(SaveManager.profile.research_points, real_research, "real profile untouched")


func test_menu_offers_the_workshop() -> void:
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(1)
	main.call("show_workshop")
	await wait_physics_frames(1)
	assert_eq(String(main.get("_screen").name), "WorkshopScreen")
