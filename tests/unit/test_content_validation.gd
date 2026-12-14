extends GutTest
## The validator must catch broken content instead of letting it reach gameplay.


func test_minimal_registry_is_valid() -> void:
	var errors := ContentFixtures.minimal_registry().validate()
	assert_eq(errors.size(), 0, "\n".join(errors))


func test_duplicate_id_is_rejected() -> void:
	var reg := ContentFixtures.minimal_registry()
	var again := ContentFixtures.number_property(&"hardness")
	assert_false(reg.register(again))
	assert_gt(reg.validate().size(), 0)


func test_appearance_shared_only_by_real_specimens_is_flagged_as_leak() -> void:
	var reg := ContentFixtures.minimal_registry()
	var look := ContentFixtures.appearance(&"lonely")
	reg.register(look)
	reg.register(ContentFixtures.specimen(&"real_lonely", reg.materials[&"rock"], look))
	var errors := "\n".join(reg.validate())
	assert_string_contains(errors, "appearance 'lonely' needs at least one REAL and one FAKE")


func test_tool_measuring_property_a_material_lacks_is_flagged() -> void:
	var reg := ContentFixtures.minimal_registry()
	var density := ContentFixtures.number_property(&"density")
	reg.register(density)
	reg.register(ContentFixtures.tool(&"scale", density))
	var errors := "\n".join(reg.validate())
	assert_string_contains(errors, "tool 'scale' measures 'density' but material")


func test_clue_that_states_the_answer_is_flagged() -> void:
	var reg := ContentFixtures.minimal_registry()
	reg.tools[&"scratcher"].measurements[0].clue_bins[0].text = "This is clearly fake."
	assert_string_contains("\n".join(reg.validate()), "states a verdict")


func test_category_bins_must_cover_every_value() -> void:
	var texture := ContentFixtures.category_property(&"texture", PackedStringArray(["A", "B"]))
	var only_a := ClueBin.new()
	only_a.clue_id = &"a"
	only_a.text = "Looks like A."
	only_a.match_value = "A"
	var m := ToolMeasurement.new()
	m.property = texture
	var bins: Array[ClueBin] = [only_a]
	m.clue_bins = bins
	assert_string_contains("\n".join(m.validate("tool 'x'")), "value 'B' must match exactly one clue bin")


func test_category_weights_must_match_categories() -> void:
	var texture := ContentFixtures.category_property(&"texture", PackedStringArray(["A", "B"]))
	var spec := ContentFixtures.category_spec(texture, PackedStringArray(["A", "B"]), PackedFloat32Array([1.0]))
	assert_string_contains("\n".join(spec.validate("material 'm'")), "differ in length")


func test_number_spec_outside_property_range_is_flagged() -> void:
	var hardness := ContentFixtures.number_property(&"hardness", 1.0, 10.0)
	var spec := ContentFixtures.number_spec(hardness, 0.5, 12.0)
	assert_string_contains("\n".join(spec.validate("material 'm'")), "outside the property's valid range")


func test_damage_only_measurement_on_safe_tool_is_flagged() -> void:
	var reg := ContentFixtures.minimal_registry()
	var t: ToolDefinition = reg.tools[&"scratcher"]
	t.measurements[0].requires_damage = true
	var errors := "\n".join(t.validate())
	assert_string_contains(errors, "requires damage but the tool can never damage")


func test_missing_content_folder_reports_error_not_crash() -> void:
	var reg := ContentRegistry.new()
	reg.load_from("res://does_not_exist")
	assert_gt(reg.load_errors.size(), 0)


func test_no_starting_tool_is_flagged() -> void:
	var reg := ContentFixtures.minimal_registry()
	reg.tools[&"scratcher"].starts_owned = false
	assert_string_contains("\n".join(reg.validate()), "no tool has starts_owned")
