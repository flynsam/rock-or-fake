class_name PerkModifiers
extends RefCounted
## The combined effect of a run's active perks. Neutral by default, so every
## system can read it without checking whether perks exist.

var real_sale_multiplier: float = 1.0
var lucky_double_chance: float = 0.0
var scrap_multiplier: float = 1.0
var penalty_multiplier: float = 1.0
var damage_chance_multiplier: float = 1.0
var damage_severity_multiplier: float = 1.0
var destructive_wear_multiplier: float = 1.0
## 0 = off; otherwise every Nth specimen of the run gets a free clue.
var free_clue_every: int = 0
var known_look_noise_cut: float = 0.0
var auction_price_multiplier: float = 1.0
var allowance_bonus: int = 0
var allowance_price_multiplier: float = 1.0


## `extra` = effects that are not perks (the current market twist).
static func from_perks(perks: Array[PerkDefinition], extra: Array[PerkEffect] = []) -> PerkModifiers:
	var m := PerkModifiers.new()
	var bundles: Array[Array] = [extra]
	for p in perks:
		bundles.append(p.effects)
	for bundle in bundles:
		for e: PerkEffect in bundle:
			match e.kind:
				PerkEffect.Kind.REAL_SALE_MULTIPLIER:
					m.real_sale_multiplier *= e.amount
				PerkEffect.Kind.LUCKY_DOUBLE_CHANCE:
					m.lucky_double_chance = clampf(m.lucky_double_chance + e.amount, 0.0, 1.0)
				PerkEffect.Kind.SCRAP_MULTIPLIER:
					m.scrap_multiplier *= e.amount
				PerkEffect.Kind.PENALTY_MULTIPLIER:
					m.penalty_multiplier *= e.amount
				PerkEffect.Kind.DAMAGE_CHANCE_MULTIPLIER:
					m.damage_chance_multiplier *= e.amount
				PerkEffect.Kind.DESTRUCTIVE_WEAR_MULTIPLIER:
					m.destructive_wear_multiplier *= e.amount
				PerkEffect.Kind.FREE_CLUE_EVERY:
					var n := roundi(e.amount)
					m.free_clue_every = n if m.free_clue_every == 0 else mini(m.free_clue_every, n)
				PerkEffect.Kind.KNOWN_LOOK_NOISE_CUT:
					m.known_look_noise_cut = clampf(m.known_look_noise_cut + e.amount, 0.0, 1.0)
				PerkEffect.Kind.AUCTION_PRICE_MULTIPLIER:
					m.auction_price_multiplier *= e.amount
				PerkEffect.Kind.ALLOWANCE_BONUS:
					m.allowance_bonus += roundi(e.amount)
				PerkEffect.Kind.ALLOWANCE_PRICE_MULTIPLIER:
					m.allowance_price_multiplier *= e.amount
				PerkEffect.Kind.DAMAGE_SEVERITY_MULTIPLIER:
					m.damage_severity_multiplier *= e.amount
	return m


## Applies the tool-wide effects to an EffectiveTool built for this run.
## The tool's damage profile is replaced by a modified copy, never edited.
func apply_to(tool: EffectiveTool) -> void:
	if tool.damage == null or not tool.damage.is_destructive():
		return
	if not is_equal_approx(damage_chance_multiplier, 1.0):
		var d := tool.damage.duplicate() as DamageProfile
		d.probability = clampf(d.probability * damage_chance_multiplier, 0.0, 1.0)
		tool.damage = d
	if not is_equal_approx(damage_severity_multiplier, 1.0):
		var d2 := tool.damage.duplicate() as DamageProfile
		d2.real_severity = clampf(d2.real_severity * damage_severity_multiplier, 0.0, 1.0)
		d2.fake_severity = clampf(d2.fake_severity * damage_severity_multiplier, 0.0, 1.0)
		tool.damage = d2
	if not is_equal_approx(destructive_wear_multiplier, 1.0):
		tool.wear_per_use = maxi(0, roundi(tool.wear_per_use * destructive_wear_multiplier))
