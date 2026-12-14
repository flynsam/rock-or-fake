class_name PerkView
extends RefCounted
## Player-facing description of a perk (offer card or active list).

var perk_id: StringName
var display_name: String
var description: String
var downside: String
var rarity: String
var playstyle: String


static func from_definition(p: PerkDefinition) -> PerkView:
	var v := PerkView.new()
	v.perk_id = p.id
	v.display_name = p.display_name
	v.description = p.description
	v.downside = p.downside
	v.rarity = GameEnums.rarity_name(p.rarity).capitalize()
	v.playstyle = p.playstyle
	return v
