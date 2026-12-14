extends GutTest
## Versioned, validated save data (GDD §19).

var defaults: PlayerProfile


func before_each() -> void:
	var tools: Array[String] = ["screwdriver", "nail"]
	var markets: Array[String] = ["flea_market"]
	defaults = PlayerProfile.create_default(tools, markets)


func _sample_profile() -> PlayerProfile:
	var p := defaults.clone()
	p.grant_tool("magnifier")
	p.research_points = 37
	p.purchased_research.append("quartz_recognition")
	p.reputation = 12
	p.discovered_materials.append("quartz")
	p.collection["real_quartz_cluster"] = 3
	p.settings["master_volume"] = 0.4
	p.best_stats["best_stage"] = 2
	return p


func test_round_trip_preserves_everything() -> void:
	var original := _sample_profile()
	var result := SaveCodec.decode_json(SaveCodec.to_json(original), defaults)
	assert_true(result.parsed_ok)
	assert_eq(result.warnings.size(), 0, "\n".join(result.warnings))
	assert_eq(SaveCodec.encode(result.profile), SaveCodec.encode(original))


func test_save_contains_version() -> void:
	assert_eq(SaveCodec.encode(defaults)["save_version"], SaveCodec.CURRENT_VERSION)


func test_garbage_text_gives_defaults_without_crash() -> void:
	for text: String in ["", "{{{", "null", "42", "[1,2,3]", "\"hello\""]:
		var result := SaveCodec.decode_json(text, defaults)
		assert_false(result.parsed_ok, "'%s' should not parse as a save" % text)
		assert_eq(SaveCodec.encode(result.profile), SaveCodec.encode(defaults))
		assert_gt(result.warnings.size(), 0)


func test_missing_fields_use_defaults() -> void:
	var result := SaveCodec.decode({"save_version": 1, "research_points": 9}, defaults)
	assert_true(result.parsed_ok)
	assert_eq(result.profile.research_points, 9)
	assert_eq(result.profile.owned_tools, defaults.owned_tools)
	assert_eq(result.profile.settings, PlayerProfile.DEFAULT_SETTINGS)
	assert_gt(result.warnings.size(), 0)


func test_wrong_types_are_replaced_not_crashing() -> void:
	var bad := {
		"save_version": 1,
		"owned_tools": "screwdriver",
		"research_points": "lots",
		"purchased_research": [1, null, "ok_node", "ok_node"],
		"reputation": -50,
		"unlocked_markets": {},
		"discovered_materials": [[], "quartz"],
		"collection": {"real_quartz_cluster": -2, "fake_plastic_quartz": 4, "x": "y"},
		"settings": {"master_volume": 7.5, "fullscreen": "yes"},
		"best_stats": {"best_stage": -1, "runs_started": 3},
	}
	var result := SaveCodec.decode(bad, defaults)
	var p := result.profile
	assert_true(result.parsed_ok)
	assert_eq(p.owned_tools, defaults.owned_tools)
	assert_eq(p.research_points, 0)
	assert_eq(p.purchased_research, ["ok_node"] as Array[String])
	assert_eq(p.reputation, 0, "reputation floors at 0")
	assert_eq(p.unlocked_markets, defaults.unlocked_markets)
	assert_eq(p.discovered_materials, ["quartz"] as Array[String])
	assert_eq(p.collection, {"fake_plastic_quartz": 4})
	assert_eq(p.settings["master_volume"], 1.0)
	assert_eq(p.settings["fullscreen"], false)
	assert_eq(p.best_stats["best_stage"], 0)
	assert_eq(p.best_stats["runs_started"], 3)


func test_json_floats_become_ints() -> void:
	var result := SaveCodec.decode_json('{"save_version": 1.0, "research_points": 15.0}', defaults)
	assert_eq(result.profile.research_points, 15)
	assert_eq(typeof(result.profile.research_points), TYPE_INT)


func test_newer_version_is_flagged_and_not_loaded() -> void:
	var result := SaveCodec.decode({"save_version": SaveCodec.CURRENT_VERSION + 1, "research_points": 999}, defaults)
	assert_true(result.is_newer_version)
	assert_false(result.parsed_ok)
	assert_eq(result.profile.research_points, 0)


func test_missing_version_is_treated_as_v1() -> void:
	var result := SaveCodec.decode({"research_points": 4}, defaults)
	assert_true(result.parsed_ok)
	assert_eq(result.profile.research_points, 4)


func test_decoding_never_mutates_defaults() -> void:
	SaveCodec.decode({"save_version": 1, "owned_tools": ["hammer"]}, defaults)
	assert_eq(defaults.owned_tools, ["screwdriver", "nail"] as Array[String])
