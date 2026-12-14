extends GutTest
## Validates the real game content in res://resources.

var reg: ContentRegistry


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)


func test_shipped_content_has_no_errors() -> void:
	var errors := reg.validate()
	assert_eq(errors.size(), 0, "content errors:\n" + "\n".join(errors))


func test_mvp_content_counts() -> void:
	assert_between(reg.specimens.size(), 10, 15, "GDD §20.1: 10-15 specimen definitions")
	var real_materials := 0
	var fake_materials := 0
	for m: MaterialDefinition in reg.materials.values():
		if m.identity == GameEnums.Identity.REAL:
			real_materials += 1
		else:
			fake_materials += 1
	assert_gte(real_materials, 4, "about four real materials")
	assert_gte(fake_materials, 3, "about three fake materials")


func test_four_destructive_starting_tools_and_nondestructive_unlocks() -> void:
	for tool_id: StringName in [&"screwdriver", &"hammer", &"nail", &"blade"]:
		var t := reg.get_tool(tool_id)
		assert_not_null(t, "tool %s exists" % tool_id)
		if t != null:
			assert_true(t.starts_owned, "%s is owned at start (D1)" % tool_id)
			assert_true(t.is_destructive(), "%s is destructive" % tool_id)
			assert_eq(t.generation, 1)
	var unlockable_safe := 0
	for t: ToolDefinition in reg.tools.values():
		if not t.starts_owned and not t.is_destructive():
			unlockable_safe += 1
			assert_gt(t.research_cost, 0, "%s must cost research to unlock (D15)" % t.id)
	assert_gte(unlockable_safe, 2, "at least two nondestructive unlocks (GDD §6.2)")


func test_tool_prices_match_gdd_table() -> void:
	var expected := {
		# [research to unlock (D15), copy price, uses per copy (D16), damage chance]
		&"screwdriver": [0, 15, 10, 0.35], &"hammer": [0, 25, 12, 0.50], &"nail": [0, 6, 8, 0.20], &"blade": [0, 18, 8, 0.30],
		&"magnifier": [30, 20, 20, 0.0], &"uv_flashlight": [40, 45, 15, 0.0], &"magnet": [60, 25, 30, 0.0],
	}
	for tool_id: StringName in expected:
		var t := reg.get_tool(tool_id)
		var row: Array = expected[tool_id]
		assert_eq(t.research_cost, row[0], "%s research cost" % tool_id)
		assert_eq(t.copy_price, row[1], "%s copy price" % tool_id)
		assert_eq(t.uses_per_copy, row[2], "%s uses per copy" % tool_id)
		assert_eq(t.allowance_cost, 1, "%s allowance cost" % tool_id)
		assert_almost_eq(t.damage.probability, float(row[3]), 0.0001, "%s damage chance" % tool_id)


func test_flea_market_matches_gdd_starting_values() -> void:
	var m := reg.get_market(&"flea_market")
	assert_not_null(m)
	assert_eq(m.starting_cash, 100)
	assert_eq(m.allowance, 30)
	assert_eq(m.profit_target, 300)
	assert_eq(m.free_sample_allowance_cost, 1)
	assert_eq(m.auction_allowance_cost, 2)
	assert_almost_eq(m.false_certify_penalty_rate, 1.0, 0.0001, "U4: 100% penalty")
	assert_true(m.unlocked_by_default)


func test_flea_market_free_pool_is_roughly_fifty_fifty() -> void:
	var m := reg.get_market(&"flea_market")
	var real_w := 0.0
	var total := 0.0
	for e in m.free_pool:
		total += e.effective_weight()
		if e.specimen.get_identity() == GameEnums.Identity.REAL:
			real_w += e.effective_weight()
	assert_almost_eq(real_w / total, 0.5, 0.05, "GDD §9.2: starting prior 50/50")


func test_every_specimen_value_is_sane() -> void:
	for s: SpecimenDefinition in reg.specimens.values():
		if s.get_identity() == GameEnums.Identity.REAL:
			assert_eq(s.scrap_value, 0, "%s: real specimens have no scrap value" % s.id)
		else:
			assert_lt(s.scrap_value, s.base_value, "%s: scrap below claimed value" % s.id)
