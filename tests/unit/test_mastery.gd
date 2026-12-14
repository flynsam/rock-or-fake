extends GutTest
## Phase 9 / D15: tool mastery is bought with research points at any time,
## also mid-market, and new tools are unlocked with research.

var reg: ContentRegistry
var profile: PlayerProfile


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)


func before_each() -> void:
	profile = reg.new_profile()


func _session(seed_value: int = 5) -> RunSession:
	return RunSession.new(reg, profile, reg.get_run(&"flea_run"), seed_value)


func _view(s: RunSession, tool_id: StringName) -> ToolView:
	for v in s.tool_views():
		if v.tool_id == tool_id:
			return v
	return null


func test_mastery_bought_mid_market_applies_to_the_next_test() -> void:
	var s := _session()
	watch_signals(s)
	profile.research_points = 50
	assert_true(s.acquire_free_sample().ok)
	assert_eq(_view(s, &"uv_flashlight").owned, false)
	assert_eq(_view(s, &"nail").allowance_saver_chance, 0.0)
	var r := s.buy_upgrade(&"nail", &"nail_mastery")
	assert_true(r.ok, r.message)
	assert_signal_emitted(s, "tools_changed")
	assert_eq(profile.research_points, 42)
	assert_almost_eq(_view(s, &"nail").allowance_saver_chance, 0.06, 1e-6, "takes effect at once")
	assert_eq(s.run.tool_levels.get("nail/nail_mastery"), 1)


func test_tool_unlocked_mid_market_can_be_used_at_once() -> void:
	var s := _session()
	profile.research_points = 40
	assert_true(s.acquire_free_sample().ok)
	assert_eq(s.examine(&"magnifier").error_code, &"tool_not_owned")
	assert_true(s.unlock_tool(&"magnifier").ok)
	assert_true(_view(s, &"magnifier").owned)
	assert_eq(s.examine(&"magnifier").error_code, &"worn_out", "D16: unlocking teaches the tool; copies are bought")
	assert_true(s.buy_tool_copy(&"magnifier").ok)
	var exam := s.examine(&"magnifier")
	assert_true(exam.ok, exam.message)
	assert_true(profile.owns_tool("magnifier"), "unlocks are permanent")


func test_failed_purchase_changes_nothing() -> void:
	var s := _session()
	profile.research_points = 3
	var levels := s.run.tool_levels.duplicate()
	assert_eq(s.buy_upgrade(&"nail", &"nail_mastery").error_code, &"insufficient_research")
	assert_eq(s.unlock_tool(&"magnet").error_code, &"insufficient_research")
	assert_eq(s.run.tool_levels, levels)
	assert_eq(profile.research_points, 3)


func test_research_earned_in_a_run_can_be_spent_in_the_same_run() -> void:
	var s := _session(7)
	assert_eq(profile.research_points, 0)
	while profile.research_points < 8 and s.acquire_free_sample().ok:
		var real := s._current.hidden_identity() == GameEnums.Identity.REAL
		s.classify(GameEnums.Classification.ROCK if real else GameEnums.Classification.FAKE)
	assert_gte(profile.research_points, 8, "correct calls and discoveries pay research")
	assert_true(s.buy_upgrade(&"screwdriver", &"screwdriver_mastery").ok)


func test_every_tool_has_a_mastery_path() -> void:
	for t: ToolDefinition in reg.tools.values():
		assert_eq(t.upgrades.size(), 1, "%s has one mastery path" % t.id)
		for a in t.upgrades:
			assert_lte(a.cost_for_level(1), 12, "%s/%s first level is affordable after a run" % [t.id, a.id])


func test_loupe_gives_the_magnifier_a_coating_reading_without_damage() -> void:
	var levels: Dictionary[StringName, int] = {&"magnifier_mastery": 2}
	var base := EffectiveTool.build(reg.get_tool(&"magnifier"), {&"magnifier_mastery": 1} as Dictionary[StringName, int])
	var loupe := EffectiveTool.build(reg.get_tool(&"magnifier"), levels)
	assert_eq(base.measurements.size(), 1)
	assert_eq(loupe.measurements.size(), 2)
	assert_eq(loupe.measurements[1].property.id, &"surface_coating")
	assert_false(loupe.measurements[1].requires_damage)
	assert_false(reg.get_tool(&"magnifier").is_destructive())


func test_market_screen_opens_the_workshop_mid_market() -> void:
	var registry := Content.get_registry()
	var p := registry.new_profile()
	p.research_points = 40
	var real_research := SaveManager.profile.research_points
	var session := RunSession.new(registry, p, registry.get_run(&"flea_run"), 321)
	var screen: Control = load("res://scenes/market/MarketScreen.tscn").instantiate()
	screen.bind(session)
	add_child_autofree(screen)
	await wait_physics_frames(1)
	(screen.get("_sample_button") as Button).pressed.emit()
	var open: Button = screen.find_child("WorkshopButton", true, false)
	assert_not_null(open)
	open.pressed.emit()
	await wait_physics_frames(1)
	var workshop: Control = screen.get("workshop")
	assert_not_null(workshop)
	var unlock: Button = workshop.find_child("Unlock_magnifier", true, false)
	assert_not_null(unlock)
	assert_false(unlock.disabled)
	unlock.pressed.emit()
	assert_true(session.run.owns_tool(&"magnifier"), "the open run gets the tool")
	await wait_physics_frames(1)
	var back: Button = null
	for b in workshop.find_children("*", "Button", true, false):
		if (b as Button).text == "Back to market":
			back = b
	assert_not_null(back)
	back.pressed.emit()
	await wait_physics_frames(1)
	assert_null(screen.get("workshop"))
	assert_true(session.has_specimen(), "the market carries on where it was")
	assert_eq(SaveManager.profile.research_points, real_research, "real profile untouched")


# --- D16: durability, copies, Savings ------------------------------------------------

func test_savings_buy_copies_between_runs_and_mastery_adds_uses() -> void:
	var ws := WorkshopService.new(reg.tools)
	profile.savings = 100
	assert_eq(profile.uses_left("uv_flashlight"), 0)
	assert_eq(ws.buy_copy_with_savings(profile, &"uv_flashlight").error_code, &"tool_not_owned")
	assert_true(ws.buy_copy_with_savings(profile, &"nail").ok)
	assert_eq(profile.savings, 94)
	assert_eq(profile.uses_left("nail"), 16)
	profile.grant_tool("uv_flashlight")
	profile.set_tool_level("uv_flashlight", "uv_flashlight_mastery", 4)
	var r := ws.buy_copy_with_savings(profile, &"uv_flashlight")
	assert_true(r.ok)
	assert_eq(int(r.data["uses"]), 21, "15 uses +40% from mastery")
	profile.savings = 1
	assert_eq(ws.buy_copy_with_savings(profile, &"nail").error_code, &"insufficient_savings")


func test_new_profile_has_one_copy_of_each_starter_tool() -> void:
	var p := reg.new_profile()
	for id in reg.starting_tool_ids():
		assert_eq(p.uses_left(id), reg.get_tool(StringName(id)).uses_per_copy)
	assert_eq(p.uses_left("magnifier"), 0)


func test_stock_survives_save_and_old_saves_get_starter_copies() -> void:
	var p := reg.new_profile()
	p.tool_stock["nail"] = 3
	var back := SaveCodec.decode_json(SaveCodec.to_json(p), reg.new_profile())
	assert_eq(back.profile.uses_left("nail"), 3)
	var old := SaveCodec.encode(p)
	old["save_version"] = 2
	old.erase("tool_stock")
	var migrated := SaveCodec.decode(old, reg.new_profile())
	assert_true(migrated.parsed_ok)
	assert_eq(migrated.profile.uses_left("screwdriver"), 10, "v2 save gets the starter copies")
	var bad := SaveCodec.encode(p)
	bad["tool_stock"] = {"nail": -4, "hammer": "x", "blade": 2}
	var cleaned := SaveCodec.decode(bad, reg.new_profile())
	assert_eq(cleaned.profile.tool_stock, {"blade": 2})


func test_demolition_discount_destructive_tools_never_wear() -> void:
	var s := RunSession.new(reg, profile, reg.get_run(&"flea_run"), 5)
	s.run.perk_ids.append(&"demolition_discount")
	var perks: Array[PerkDefinition] = [reg.get_perk(&"demolition_discount")]
	s.run.perk_mods = PerkModifiers.from_perks(perks)
	profile.tool_stock["hammer"] = 0
	assert_true(s.acquire_free_sample().ok)
	assert_true(s.examine(&"hammer").ok, "no wear needed")
	assert_eq(profile.uses_left("hammer"), 0)
