extends GutTest
## SpecimenInstance, SpecimenFactory and SpecimenView (GDD §4, §25 specimen tests, §26).

var reg: ContentRegistry


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)


func _factory(seed_value: int = 1) -> SpecimenFactory:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return SpecimenFactory.new(rng)


func test_definition_can_be_loaded_from_disk() -> void:
	var def := load("res://resources/specimens/real_quartz_cluster.tres") as SpecimenDefinition
	assert_not_null(def)
	assert_eq(def.get_identity(), GameEnums.Identity.REAL)
	assert_eq(def.material.id, &"quartz")


func test_instance_created_from_real_and_fake_definitions() -> void:
	var f := _factory()
	var real := f.create(reg.get_specimen(&"real_quartz_cluster"))
	var fake := f.create(reg.get_specimen(&"fake_plastic_quartz"))
	assert_eq(real.hidden_identity(), GameEnums.Identity.REAL)
	assert_eq(fake.hidden_identity(), GameEnums.Identity.FAKE)
	assert_eq(real.state(), GameEnums.SpecimenState.GENERATED)
	assert_eq(real.classification(), GameEnums.Classification.UNDECIDED)
	assert_eq(real.condition(), 1.0)


func test_every_definition_rolls_valid_properties() -> void:
	var f := _factory(42)
	for def: SpecimenDefinition in reg.specimens.values():
		for i in 50:
			var inst := f.create(def)
			for spec in def.material.properties:
				var value: Variant = inst.hidden_property(spec.property_id())
				assert_true(spec.can_produce(value), "%s.%s = %s" % [def.id, spec.property_id(), value])
			var v := def.value_variance
			assert_between(inst.hidden_rolled_value(), floori(def.base_value * (1.0 - v)), ceili(def.base_value * (1.0 + v)))
			assert_true(def.appearance.visual_variants.has(inst.appearance_variant()))


func test_instance_ids_are_unique() -> void:
	var f := _factory()
	var def := reg.get_specimen(&"real_quartz_cluster")
	var ids := {}
	for i in 500:
		ids[f.create(def).specimen_id()] = true
	assert_eq(ids.size(), 500)


func test_same_seed_gives_same_rolls() -> void:
	var def := reg.get_specimen(&"fake_resin_obsidian")
	var a := _factory(7).create(def)
	var b := _factory(7).create(def)
	assert_eq(a.hidden_rolled_value(), b.hidden_rolled_value())
	for prop_id: StringName in a.hidden_property_ids():
		assert_eq(a.hidden_property(prop_id), b.hidden_property(prop_id))


func test_category_rolls_follow_weights() -> void:
	# Calcite fluorescence: NONE 0.4 / WEAK 0.3 / STRONG 0.3
	var f := _factory(99)
	var def := reg.get_specimen(&"real_calcite_rhomb")
	var counts := {"NONE": 0, "WEAK": 0, "STRONG": 0}
	var n := 6000
	for i in n:
		counts[f.create(def).hidden_property(&"fluorescence")] += 1
	assert_almost_eq(float(counts["NONE"]) / n, 0.4, 0.03)
	assert_almost_eq(float(counts["WEAK"]) / n, 0.3, 0.03)
	assert_almost_eq(float(counts["STRONG"]) / n, 0.3, 0.03)


func test_rolled_properties_are_isolated_copies() -> void:
	var props := {&"hardness": 7.0}
	var inst := SpecimenInstance.new("X-1", reg.get_specimen(&"real_quartz_cluster"), props, 100, "v")
	props[&"hardness"] = 1.0
	assert_eq(inst.hidden_property(&"hardness"), 7.0)


func test_identity_never_changes_through_lifecycle_damage_or_classification() -> void:
	var inst := _factory().create(reg.get_specimen(&"fake_plastic_quartz"))
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	inst.reduce_condition(1.0)
	assert_true(inst.is_destroyed())
	assert_true(inst.record_classification(GameEnums.Classification.ROCK).ok, "destroyed specimens can still be classified (D12)")
	assert_eq(inst.hidden_identity(), GameEnums.Identity.FAKE)
	assert_eq(inst.hidden_material().id, &"plastic")


func test_condition_stays_in_range() -> void:
	var inst := _factory().create(reg.get_specimen(&"real_quartz_cluster"))
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	assert_almost_eq(inst.reduce_condition(0.3), 0.3, 0.0001)
	assert_almost_eq(inst.damage_level(), 0.3, 0.0001)
	assert_almost_eq(inst.reduce_condition(5.0), 0.7, 0.0001)
	assert_eq(inst.condition(), 0.0)
	assert_eq(inst.reduce_condition(-1.0), 0.0, "negative damage is ignored")
	assert_eq(inst.condition(), 0.0)
	assert_false(inst.can_examine(), "destroyed specimens cannot be examined (D12)")


func test_valid_transitions() -> void:
	var inst := _factory().create(reg.get_specimen(&"real_quartz_cluster"))
	for target: GameEnums.SpecimenState in [GameEnums.SpecimenState.LISTED, GameEnums.SpecimenState.AVAILABLE,
			GameEnums.SpecimenState.EXAMINING, GameEnums.SpecimenState.AVAILABLE,
			GameEnums.SpecimenState.CLASSIFIED, GameEnums.SpecimenState.SOLD]:
		assert_true(inst.transition_to(target).ok, "-> %s" % GameEnums.state_name(target))


func test_invalid_transitions_are_refused() -> void:
	var inst := _factory().create(reg.get_specimen(&"real_quartz_cluster"))
	var r := inst.transition_to(GameEnums.SpecimenState.SOLD)
	assert_false(r.ok)
	assert_eq(r.error_code, &"invalid_transition")
	assert_eq(inst.state(), GameEnums.SpecimenState.GENERATED)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	inst.transition_to(GameEnums.SpecimenState.CLASSIFIED)
	inst.transition_to(GameEnums.SpecimenState.SOLD)
	assert_false(inst.transition_to(GameEnums.SpecimenState.SOLD).ok, "cannot be sold twice")
	assert_false(inst.transition_to(GameEnums.SpecimenState.EXAMINING).ok, "cannot examine after finalising")


func test_classification_rules() -> void:
	var inst := _factory().create(reg.get_specimen(&"real_quartz_cluster"))
	assert_false(inst.record_classification(GameEnums.Classification.ROCK).ok, "not on the table yet")
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	assert_false(inst.record_classification(GameEnums.Classification.UNDECIDED).ok)
	assert_true(inst.record_classification(GameEnums.Classification.FAKE).ok)
	assert_eq(inst.classification(), GameEnums.Classification.FAKE)
	var again := inst.record_classification(GameEnums.Classification.ROCK)
	assert_false(again.ok, "cannot classify twice")
	assert_eq(inst.classification(), GameEnums.Classification.FAKE)
	assert_eq(inst.reduce_condition(0.5), 0.0, "finalised specimens take no further damage")


func test_acquisition_only_before_table() -> void:
	var inst := _factory().create(reg.get_specimen(&"real_quartz_cluster"))
	assert_false(inst.set_acquisition(GameEnums.AcquisitionSource.AUCTION, -5).ok)
	assert_true(inst.set_acquisition(GameEnums.AcquisitionSource.AUCTION, 40).ok)
	assert_eq(inst.acquisition_cost(), 40)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	assert_false(inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0).ok)


func test_view_contains_no_hidden_information() -> void:
	var f := _factory()
	var real_view := SpecimenView.from_instance(f.create(reg.get_specimen(&"real_quartz_cluster")))
	var fake_view := SpecimenView.from_instance(f.create(reg.get_specimen(&"fake_plastic_quartz")))
	var forbidden := ["identity", "material", "definition", "definition_id", "rolled_value", "value", "properties", "display_name"]
	var dict := real_view.to_dictionary()
	for key: String in forbidden:
		assert_false(dict.has(key), "view must not expose '%s'" % key)
	var view_props := []
	for p: Dictionary in real_view.get_property_list():
		view_props.append(p["name"])
	for key: String in forbidden:
		assert_false(view_props.has(key), "SpecimenView must not have a '%s' field" % key)
	# A real specimen and its imitation look identical to the UI before reveal.
	assert_eq(real_view.public_name, fake_view.public_name)
	assert_eq(real_view.appearance_id, fake_view.appearance_id)
	var text := JSON.stringify(dict).to_lower()
	for leak: String in ["quartz cluster", "budget quartz", "plastic", "real_", "fake_"]:
		assert_false(text.contains(leak), "view text leaks '%s'" % leak)
