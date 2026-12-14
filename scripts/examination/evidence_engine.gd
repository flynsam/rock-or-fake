class_name EvidenceEngine
extends RefCounted
## Turns real specimen properties into observations and clues, and keeps the
## hidden probability estimate (GDD §5, §17.3 EvidenceEngine).
##
## Likelihoods are DERIVED, not hand-authored: P(clue | material, tool) is
## computed from the material's property distribution and the tool's
## resolution, noise and clue bins. So a clue can never be fabricated or
## contradict the specimen data (GDD §5.2 rules 5-6, Principle 14).
##
## The posterior is over candidate materials:
##   P(m | E) ∝ prior(m) · Π_groups P(clue_g | m) · Π_rolls P(hit or miss | m)
##   P(REAL | E) = Σ_{m real} P(m | E)
## Only the most informative observation per evidence group is used (§5.4).

## Floor applied to likelihoods so an unexpected observation can never zero
## out every candidate.
const MIN_LIKELIHOOD := 1e-9
## Integration points across a NUMBER range.
const NUMBER_SAMPLES := 64

var _materials: Dictionary[StringName, MaterialDefinition]
var _cache: Dictionary[String, PackedFloat64Array] = {}


func _init(materials: Dictionary[StringName, MaterialDefinition]) -> void:
	_materials = materials


# --- Observation --------------------------------------------------------------

## Measures one property of the specimen through the tool's measurement.
## Returns null only if the specimen lacks the property (content validation
## prevents this).
func observe(instance: SpecimenInstance, tool: ToolDefinition, measurement: ToolMeasurement,
		rng: RandomNumberGenerator, sequence: int) -> Observation:
	var prop := measurement.property
	var true_value: Variant = instance.hidden_property(prop.id)
	if true_value == null:
		push_error("EvidenceEngine: specimen %s has no property %s" % [instance.specimen_id(), prop.id])
		return null
	var observed: Variant = true_value
	if prop.kind == GameEnums.PropertyKind.NUMBER:
		var v := float(true_value)
		if measurement.noise_sd > 0.0:
			v += rng.randfn(0.0, measurement.noise_sd)
		if measurement.resolution > 0.0:
			v = snappedf(v, measurement.resolution)
		observed = v
	var bin := measurement.bin_for(observed)
	var o := Observation.new()
	o.test_id = "%s#%d:%s" % [instance.specimen_id(), sequence, prop.id]
	o.tool_id = tool.id
	o.measurement = measurement
	o.property_id = prop.id
	o.evidence_group = prop.evidence_group
	o.observed_value = observed
	o.bin_index = measurement.clue_bins.find(bin)
	o.clue_id = bin.clue_id
	o.clue_text = bin.text
	o.sequence = sequence
	return o


## Fills the internal strength/information of an observation using the
## specimen's prior, then adds it to the evidence state.
func record(state: EvidenceState, observation: Observation) -> void:
	observation.information = expected_information(observation.measurement, state.prior)
	var p_bin_real := 0.0
	var p_bin_fake := 0.0
	var w_real := 0.0
	var w_fake := 0.0
	for mat_id: StringName in state.prior:
		var mat := _materials.get(mat_id) as MaterialDefinition
		if mat == null:
			continue
		var l := maxf(bin_likelihoods(observation.measurement, mat)[observation.bin_index], MIN_LIKELIHOOD)
		var p: float = state.prior[mat_id]
		if mat.identity == GameEnums.Identity.REAL:
			p_bin_real += p * l
			w_real += p
		else:
			p_bin_fake += p * l
			w_fake += p
	if w_real > 0.0 and w_fake > 0.0:
		observation.evidence_strength = log((p_bin_real / w_real) / (p_bin_fake / w_fake))
	state.add(observation)


# --- Likelihoods ----------------------------------------------------------------

## P(bin | material) for every clue bin of the measurement. Sums to 1.
func bin_likelihoods(measurement: ToolMeasurement, material: MaterialDefinition) -> PackedFloat64Array:
	var key := "%d|%s" % [measurement.get_instance_id(), material.id]
	if _cache.has(key):
		return _cache[key]
	var spec := material.get_spec(measurement.property_id())
	var n := measurement.clue_bins.size()
	var out := PackedFloat64Array()
	out.resize(n)
	out.fill(0.0)
	if spec == null:
		out.fill(1.0 / n)
	else:
		match measurement.property.kind:
			GameEnums.PropertyKind.NUMBER:
				out = _number_likelihoods(measurement, spec)
			GameEnums.PropertyKind.BOOL:
				var key_value := "true" if spec.bool_value else "false"
				for i in n:
					out[i] = 1.0 if measurement.clue_bins[i].match_value == key_value else 0.0
			GameEnums.PropertyKind.CATEGORY:
				var total := 0.0
				for w in spec.weights:
					total += w
				for c in spec.categories.size():
					for i in n:
						if measurement.clue_bins[i].match_value == spec.categories[c]:
							out[i] += spec.weights[c] / total
	_cache[key] = out
	return out


func _number_likelihoods(measurement: ToolMeasurement, spec: PropertySpec) -> PackedFloat64Array:
	var n := measurement.clue_bins.size()
	var res := measurement.resolution
	var sd := measurement.noise_sd
	# Continuous upper thresholds between bins, accounting for rounding to resolution.
	var thresholds := PackedFloat64Array()
	for i in n - 1:
		var m := measurement.clue_bins[i].max_value
		thresholds.append((floor(m / res + 1e-9) + 0.5) * res if res > 0.0 else m)
	var samples := PackedFloat64Array()
	if is_equal_approx(spec.number_min, spec.number_max):
		samples.append(spec.number_min)
	else:
		for k in NUMBER_SAMPLES:
			samples.append(spec.number_min + (k + 0.5) * (spec.number_max - spec.number_min) / NUMBER_SAMPLES)
	var out := PackedFloat64Array()
	out.resize(n)
	out.fill(0.0)
	for x in samples:
		var prev_cdf := 0.0
		for i in n:
			var cdf := 1.0
			if i < n - 1:
				var t := thresholds[i]
				if sd > 0.0:
					cdf = normal_cdf((t - x) / sd)
				elif res > 0.0:
					cdf = 1.0 if x < t else 0.0
				else:
					cdf = 1.0 if x <= t else 0.0
			out[i] += maxf(cdf - prev_cdf, 0.0) / samples.size()
			prev_cdf = maxf(prev_cdf, cdf)
	return out


## Mutual information (nats) between the candidate material and this
## measurement's clue, under the given prior. Depends only on the tool and
## the prior, never on the outcome, so choosing "the most informative"
## observation cannot cherry-pick favourable results.
func expected_information(measurement: ToolMeasurement, prior: Dictionary[StringName, float]) -> float:
	var n := measurement.clue_bins.size()
	var p_bin := PackedFloat64Array()
	p_bin.resize(n)
	p_bin.fill(0.0)
	var rows: Array[PackedFloat64Array] = []
	var weights := PackedFloat64Array()
	for mat_id: StringName in prior:
		var mat := _materials.get(mat_id) as MaterialDefinition
		if mat == null:
			continue
		var row := bin_likelihoods(measurement, mat)
		rows.append(row)
		weights.append(prior[mat_id])
		for i in n:
			p_bin[i] += prior[mat_id] * row[i]
	var info := 0.0
	for r in rows.size():
		for i in n:
			var l := rows[r][i]
			if l > 0.0 and p_bin[i] > 0.0:
				info += weights[r] * l * log(l / p_bin[i])
	return info


# --- Posterior ------------------------------------------------------------------

## P(material | evidence). Falls back to the prior if no candidate fits.
func posterior(state: EvidenceState) -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	var total := 0.0
	var selected := state.selected_observations()
	for mat_id: StringName in state.prior:
		var mat := _materials.get(mat_id) as MaterialDefinition
		if mat == null:
			continue
		var p: float = state.prior[mat_id]
		for o in selected:
			p *= maxf(bin_likelihoods(o.measurement, mat)[o.bin_index], MIN_LIKELIHOOD)
		p *= damage_likelihood(state, mat)
		out[mat_id] = p
		total += p
	if total <= 0.0:
		return state.prior.duplicate()
	for mat_id: StringName in out:
		out[mat_id] /= total
	return out


## P(the recorded damage outcomes | material). Mirrors DamageSystem:
## hit chance = tool chance x fragility; on a hit, severity = base severity x
## (1 + U(-variance, variance)), clamped to [0, 1], and condition drops by it
## (to 0 = destroyed). A miss contributes 1 - chance; a hit contributes the
## chance times the density of the condition lost (or, if it destroyed the
## specimen, the chance that severity reached the remaining condition).
func damage_likelihood(state: EvidenceState, material: MaterialDefinition) -> float:
	var l := 1.0
	for r in state.damage_rolls:
		var chance := DamageSystem.damage_chance(r.profile, material)
		if not r.hit:
			l *= maxf(1.0 - chance, MIN_LIKELIHOOD)
			continue
		l *= maxf(chance * _severity_likelihood(r, material), MIN_LIKELIHOOD)
	return l


func _severity_likelihood(r: EvidenceState.DamageRoll, material: MaterialDefinition) -> float:
	const EPS := 1e-6
	var base := DamageSystem.base_severity(r.profile, material)
	var v := r.profile.severity_variance
	var lo := base * (1.0 - v)
	var hi := base * (1.0 + v)
	var destroyed := r.condition_after <= 0.0
	if v <= 0.0 or base <= 0.0:
		# No spread: the loss is exactly `base` (or destroyed if base >= condition).
		if destroyed:
			return 1.0 if base >= r.condition_before - EPS else 0.0
		return 1.0 if absf(r.lost() - base) <= EPS else 0.0
	if destroyed:
		# P(severity >= condition_before); severity is capped at 1.0.
		if hi >= 1.0 and r.condition_before >= 1.0 - EPS:
			return clampf((hi - 1.0) / (hi - lo), 0.0, 1.0)
		return clampf((hi - r.condition_before) / (hi - lo), 0.0, 1.0)
	var loss := r.lost()
	if loss < lo - EPS or loss > hi + EPS:
		return 0.0
	return 1.0 / (hi - lo)


## Hidden P(REAL | evidence). Never shown to the player (GDD §5.2, Rule 8).
func probability_real(state: EvidenceState) -> float:
	var post := posterior(state)
	var p := 0.0
	for mat_id: StringName in post:
		var mat := _materials.get(mat_id) as MaterialDefinition
		if mat != null and mat.identity == GameEnums.Identity.REAL:
			p += post[mat_id]
	return p


## Standard normal CDF via the Abramowitz-Stegun 7.1.26 erf approximation
## (max error ~1.5e-7).
static func normal_cdf(z: float) -> float:
	var x := absf(z) / sqrt(2.0)
	var t := 1.0 / (1.0 + 0.3275911 * x)
	var y := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return 0.5 * (1.0 + (y if z >= 0.0 else -y))
