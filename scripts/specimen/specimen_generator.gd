class_name SpecimenGenerator
extends RefCounted
## Picks specimen definitions from a market's weighted pools and creates
## instances (GDD §17.3 SpecimenGenerator).
##
## One generator per run: it owns the run's SpecimenFactory, so instance ids
## are unique across every market of the run.
## Free samples draw from the GENERATION stream and auction lots from the
## AUCTION stream, so buying (or skipping) auctions never changes which free
## samples appear, and the same seed always reproduces the same run.
##
## Effective weight of a pool entry = specimen.generation_weight * entry.weight.
## The hidden REAL/FAKE prior is derived from these same weights, so the
## probability engine can never disagree with what is actually generated.

var _streams: RngStreams
var _factory: SpecimenFactory


func _init(streams: RngStreams, id_prefix: String = "S") -> void:
	_streams = streams
	_factory = SpecimenFactory.new(streams.stream(RngStreams.GENERATION), id_prefix)


## A free sample for the market's table. Returned in GENERATED state; the
## market system records acquisition and moves it to AVAILABLE (Phase 7).
## Returns null if the pool has nothing to generate.
func generate_free_sample(market: MarketDefinition) -> SpecimenInstance:
	return _generate(market.free_pool, _streams.stream(RngStreams.GENERATION))


## An auction lot, returned in LISTED state (visible for bidding, identity
## and exact value still hidden). Returns null if the pool is empty.
func generate_auction_lot(market: MarketDefinition) -> SpecimenInstance:
	var instance := _generate(market.auction_pool, _streams.stream(RngStreams.AUCTION))
	if instance != null:
		instance.transition_to(GameEnums.SpecimenState.LISTED)
	return instance


func _generate(pool: Array[WeightedEntry], rng: RandomNumberGenerator) -> SpecimenInstance:
	var definition := pick_definition(pool, rng)
	if definition == null:
		push_warning("SpecimenGenerator: pool has no positive weights")
		return null
	var instance := _factory.create(definition, rng)
	instance.attach_evidence(material_prior(pool))
	return instance


## Weighted pick. Entries with no specimen or weight <= 0 are never chosen.
static func pick_definition(pool: Array[WeightedEntry], rng: RandomNumberGenerator) -> SpecimenDefinition:
	var weights := PackedFloat32Array()
	var total := 0.0
	for entry in pool:
		var w := entry.effective_weight() if entry != null else 0.0
		w = maxf(w, 0.0)
		weights.append(w)
		total += w
	if total <= 0.0:
		return null
	var index := rng.rand_weighted(weights)
	return pool[index].specimen


## Probability of each specimen definition being picked from the pool.
static func definition_probabilities(pool: Array[WeightedEntry]) -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	var total := 0.0
	for entry in pool:
		if entry != null and entry.specimen != null and entry.effective_weight() > 0.0:
			total += entry.effective_weight()
	if total <= 0.0:
		return out
	for entry in pool:
		if entry != null and entry.specimen != null and entry.effective_weight() > 0.0:
			var key := entry.specimen.id
			out[key] = out.get(key, 0.0) + entry.effective_weight() / total
	return out


## Hidden prior over materials, P(material) for a specimen drawn from the pool.
## Used by the evidence engine (Phase 3) as its starting belief.
static func material_prior(pool: Array[WeightedEntry]) -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	var defs := _definitions_by_id(pool)
	var by_def := definition_probabilities(pool)
	for def_id: StringName in by_def:
		var mat_id := defs[def_id].material.id
		out[mat_id] = out.get(mat_id, 0.0) + by_def[def_id]
	return out


## Hidden prior P(REAL) for a specimen drawn from the pool (GDD §5.2).
static func identity_prior(pool: Array[WeightedEntry]) -> float:
	var p_real := 0.0
	var defs := _definitions_by_id(pool)
	var by_def := definition_probabilities(pool)
	for def_id: StringName in by_def:
		if defs[def_id].get_identity() == GameEnums.Identity.REAL:
			p_real += by_def[def_id]
	return p_real


static func _definitions_by_id(pool: Array[WeightedEntry]) -> Dictionary[StringName, SpecimenDefinition]:
	var out: Dictionary[StringName, SpecimenDefinition] = {}
	for entry in pool:
		if entry != null and entry.specimen != null:
			out[entry.specimen.id] = entry.specimen
	return out
