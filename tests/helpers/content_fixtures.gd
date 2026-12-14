class_name ContentFixtures
extends RefCounted
## Builds small, valid content sets in code so tests do not depend on the
## shipped .tres balance values.


static func number_property(id: StringName, mn: float = 0.0, mx: float = 10.0) -> PropertyDefinition:
	var p := PropertyDefinition.new()
	p.id = id
	p.display_name = String(id)
	p.kind = GameEnums.PropertyKind.NUMBER
	p.evidence_group = StringName("%s_group" % id)
	p.min_value = mn
	p.max_value = mx
	return p


static func category_property(id: StringName, values: PackedStringArray) -> PropertyDefinition:
	var p := PropertyDefinition.new()
	p.id = id
	p.display_name = String(id)
	p.kind = GameEnums.PropertyKind.CATEGORY
	p.evidence_group = StringName("%s_group" % id)
	p.categories = values
	return p


static func number_spec(prop: PropertyDefinition, mn: float, mx: float) -> PropertySpec:
	var s := PropertySpec.new()
	s.property = prop
	s.number_min = mn
	s.number_max = mx
	return s


static func category_spec(prop: PropertyDefinition, values: PackedStringArray, weights: PackedFloat32Array) -> PropertySpec:
	var s := PropertySpec.new()
	s.property = prop
	s.categories = values
	s.weights = weights
	return s


static func material(id: StringName, identity: GameEnums.Identity, specs: Array[PropertySpec]) -> MaterialDefinition:
	var m := MaterialDefinition.new()
	m.id = id
	m.display_name = String(id)
	m.identity = identity
	m.properties = specs
	return m


static func appearance(id: StringName) -> AppearanceDefinition:
	var a := AppearanceDefinition.new()
	a.id = id
	a.public_name = "Mystery %s" % id
	a.public_description = "Looks mysterious."
	a.visual_variants = PackedStringArray(["v1", "v2"])
	return a


static func specimen(id: StringName, mat: MaterialDefinition, look: AppearanceDefinition, base_value: int = 100) -> SpecimenDefinition:
	var s := SpecimenDefinition.new()
	s.id = id
	s.display_name = String(id)
	s.material = mat
	s.appearance = look
	s.base_value = base_value
	s.scrap_value = 5
	s.generation_weight = 1.0
	return s


static func tool(id: StringName, prop: PropertyDefinition) -> ToolDefinition:
	var low := ClueBin.new()
	low.clue_id = StringName("%s_low" % id)
	low.text = "Low reading."
	low.max_value = 5.0
	var high := ClueBin.new()
	high.clue_id = StringName("%s_high" % id)
	high.text = "High reading."
	high.max_value = 99.0
	var meas := ToolMeasurement.new()
	meas.property = prop
	var bins: Array[ClueBin] = [low, high]
	meas.clue_bins = bins
	var dmg := DamageProfile.new()
	var t := ToolDefinition.new()
	t.id = id
	t.display_name = String(id)
	t.generation = 1
	t.starts_owned = true
	var list: Array[ToolMeasurement] = [meas]
	t.measurements = list
	t.damage = dmg
	return t


## A minimal valid registry: one property, a real and a fake material sharing
## one appearance, two specimens and one tool.
static func minimal_registry() -> ContentRegistry:
	var reg := ContentRegistry.new()
	var hardness := number_property(&"hardness")
	var real_mat := material(&"rock", GameEnums.Identity.REAL, [number_spec(hardness, 7.0, 7.0)] as Array[PropertySpec])
	var fake_mat := material(&"plastic", GameEnums.Identity.FAKE, [number_spec(hardness, 2.0, 3.0)] as Array[PropertySpec])
	var look := appearance(&"lump")
	reg.register(hardness)
	reg.register(real_mat)
	reg.register(fake_mat)
	reg.register(look)
	reg.register(specimen(&"real_lump", real_mat, look))
	reg.register(specimen(&"fake_lump", fake_mat, look))
	reg.register(tool(&"scratcher", hardness))
	reg.progression_rules = ProgressionRules.new()
	reg.reveal_lines = reveal_lines()
	reg.seller_notes = SellerNotes.new()
	reg.seller_notes.notes = PackedStringArray(["A fine {claim}."])
	return reg


static func reveal_lines() -> RevealLines:
	var lines := RevealLines.new()
	lines.correct_rock = PackedStringArray(["Yes {name}"])
	lines.correct_fake = PackedStringArray(["Fake {material}"])
	lines.false_certify = PackedStringArray(["Oops {material}"])
	lines.false_reject = PackedStringArray(["Ouch {name}"])
	return lines


static func entry(spec: SpecimenDefinition, weight: float = 1.0) -> WeightedEntry:
	var e := WeightedEntry.new()
	e.specimen = spec
	e.weight = weight
	return e


## A market whose free and auction pools are the given entries.
static func market(id: StringName, free: Array[WeightedEntry], auction: Array[WeightedEntry] = []) -> MarketDefinition:
	var m := MarketDefinition.new()
	m.id = id
	m.display_name = String(id)
	m.free_pool = free
	m.auction_pool = auction if not auction.is_empty() else free
	return m
