extends Control
## Inventory & Collection (GDD §16.3 #8): materials discovered so far,
## specimens identified, the tool rack (uses and mastery) and records.
## Only revealed knowledge is shown: undiscovered materials stay "???".

signal back_requested

var profile: PlayerProfile
var _tabs: TabContainer


func _ready() -> void:
	if profile == null:
		profile = SaveManager.profile
	theme = UiTheme.build(20)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)
	var title := Label.new()
	title.text = "Collection & records"
	title.add_theme_font_size_override("font_size", 44)
	root.add_child(title)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	var reg := Content.get_registry()
	_tab("Materials", material_lines(reg, profile))
	_tab("Specimens", specimen_lines(reg, profile))
	_tab("Tool rack", tool_lines(reg, profile))
	_tab("Records", record_lines(profile))
	var back := Button.new()
	back.text = "Back to menu"
	back.custom_minimum_size = Vector2(260, 56)
	back.pressed.connect(func() -> void: back_requested.emit())
	root.add_child(back)


func _tab(title: String, lines: PackedStringArray) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var label := Label.new()
	label.name = "Text"
	label.text = "\n".join(lines)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(label)
	_tabs.add_child(scroll)


static func material_lines(reg: ContentRegistry, p: PlayerProfile) -> PackedStringArray:
	var out := PackedStringArray()
	var ids: Array = reg.materials.keys()
	ids.sort()
	var found := 0
	for id: StringName in ids:
		var m := reg.materials[id]
		if p.discovered_materials.has(String(id)):
			found += 1
			var kind := "real mineral" if m.identity == GameEnums.Identity.REAL else "imitation material"
			out.append("• %s (%s). %s" % [m.display_name, kind, m.reveal_flavor])
		else:
			out.append("• ??? (not discovered yet)")
	out.insert(0, "Discovered %d of %d materials.\n" % [found, ids.size()])
	return out


static func specimen_lines(reg: ContentRegistry, p: PlayerProfile) -> PackedStringArray:
	var out := PackedStringArray()
	if p.collection.is_empty():
		out.append("Nothing identified yet. Correct calls add specimens here.")
		return out
	var ids: Array = p.collection.keys()
	ids.sort()
	for id: String in ids:
		var def := reg.get_specimen(StringName(id))
		var name := def.display_name if def != null else id
		out.append("• %s × %d" % [name, int(p.collection[id])])
	return out


static func tool_lines(reg: ContentRegistry, p: PlayerProfile) -> PackedStringArray:
	var out := PackedStringArray()
	var ids: Array = reg.tools.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return reg.tools[a].research_cost < reg.tools[b].research_cost or (reg.tools[a].research_cost == reg.tools[b].research_cost and a < b))
	for id: StringName in ids:
		var t := reg.tools[id]
		if not p.owns_tool(String(id)):
			out.append("• %s: locked (unlock for %d research in the Workshop)" % [t.display_name, t.research_cost])
			continue
		var levels := 0
		for a in t.upgrades:
			levels += p.tool_level(String(id), String(a.id))
		out.append("• %s: %d uses left · mastery ★%d · copy $%d for %d uses" % [t.display_name, p.uses_left(String(id)), levels, t.copy_price, t.uses_per_copy])
	return out


static func record_lines(p: PlayerProfile) -> PackedStringArray:
	var s := p.best_stats
	return PackedStringArray([
		"Runs started: %d" % int(s.get("runs_started", 0)),
		"Runs completed: %d" % int(s.get("runs_completed", 0)),
		"Furthest market cleared: %d" % int(s.get("best_stage", 0)),
		"Reputation: %d" % p.reputation,
		"Research points: %d" % p.research_points,
		"Savings: $%d" % p.savings,
	])
