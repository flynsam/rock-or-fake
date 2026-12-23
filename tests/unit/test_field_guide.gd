extends GutTest
## The field guide: public reference knowledge, never a peek at the specimen.

var reg: ContentRegistry


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)


func _entries(p: PlayerProfile, tool: StringName, look: StringName) -> Array[FieldGuide.Entry]:
	return FieldGuide.entries(reg, p, EffectiveTool.build(reg.get_tool(tool)), look)


func test_real_reading_is_always_known_and_fakes_only_once_caught() -> void:
	var p := reg.new_profile()
	var look := reg.get_specimen(&"real_calcite_rhomb").appearance.id
	var e := _entries(p, &"screwdriver", look)
	assert_eq(e.size(), 1)
	assert_true(e[0].is_real)
	assert_string_contains(e[0].text(), "gouges it easily")
	assert_false(e[0].text().contains("esin"))
	p.discovered_materials.append("resin")
	e = _entries(p, &"screwdriver", look)
	assert_eq(e.size(), 2)
	assert_eq(e[1].material_name, reg.materials[&"resin"].display_name)


func test_caught_fakes_only_show_for_looks_they_imitate() -> void:
	var p := reg.new_profile()
	p.discovered_materials.append("resin")
	assert_eq(_entries(p, &"nail", reg.get_specimen(&"real_pyrite_nugget").appearance.id).size(), 1)


func test_guide_is_the_same_for_a_real_and_a_fake_on_the_table() -> void:
	var texts := {}
	var truths := {}
	for seed_value in 80:
		var s := RunSession.new(reg, reg.new_profile(), reg.get_run(&"flea_run"), seed_value)
		s.acquire_free_sample()
		var look := s.current_view().appearance_id
		var text := s.guide_entries(&"hammer").map(func(e: FieldGuide.Entry) -> String: return e.text())
		if texts.has(look):
			assert_eq(text, texts[look], "depends on the look only")
		texts[look] = text
		truths["%s %s" % [look, (s.get("_current") as SpecimenInstance).hidden_identity()]] = true
	assert_gt(truths.size(), texts.size(), "both real and fake ones were checked")


func test_every_look_and_tool_has_a_real_reading() -> void:
	for look: StringName in reg.appearances:
		for tool: StringName in reg.tools:
			var e := _entries(reg.new_profile(), tool, look)
			assert_eq(e.size(), 1, "%s / %s" % [look, tool])
			assert_false(e[0].text().is_empty(), "%s / %s" % [look, tool])
