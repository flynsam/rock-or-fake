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
	var stall := StallBackdrop.new()
	stall.time_of_day = 0
	stall.table_line = 0.34
	stall.awning = 0.0
	stall.liveliness = 0.3
	add_child(stall)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	UiTheme.margins(self, 32).add_child(root)
	var plank := UiTheme.panel(Color("3b2d5c"), 16)
	root.add_child(plank)
	UiTheme.label(plank, "Collection", 42, UiTheme.SUN, true)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	var reg := Content.get_registry()
	_materials_tab(reg)
	_specimens_tab(reg)
	_tab("Tool rack", tool_lines(reg, profile))
	_tab("Records", record_lines(profile))
	UiTheme.button(root, "Back to menu", func() -> void: back_requested.emit(), UiTheme.SUN, 58).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _tab(title: String, lines: PackedStringArray) -> void:
	var box := _scroller(title)
	for line in lines:
		UiTheme.label(box, line, 22, UiTheme.INK, false, true)


func _scroller(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	return box


## One card per material; undiscovered ones are a question mark.
func _materials_tab(reg: ContentRegistry) -> void:
	var box := _scroller("Materials")
	var lines := material_lines(reg, profile)
	UiTheme.label(box, lines[0].strip_edges(), 24, UiTheme.INK, true)
	var flow := _flow(box)
	var ids: Array = reg.materials.keys()
	ids.sort()
	for i in ids.size():
		var look: AppearanceDefinition = null
		if profile.discovered_materials.has(String(ids[i])):
			for sp: SpecimenDefinition in reg.specimens.values():
				if sp.material.id == ids[i]:
					look = sp.appearance
		_card(flow, look, lines[i + 1].trim_prefix("• "))


func _specimens_tab(reg: ContentRegistry) -> void:
	var box := _scroller("Specimens")
	var lines := specimen_lines(reg, profile)
	if profile.collection.is_empty():
		UiTheme.label(box, lines[0], 22)
		return
	var flow := _flow(box)
	var ids: Array = profile.collection.keys()
	ids.sort()
	for i in ids.size():
		var def := reg.get_specimen(StringName(ids[i]))
		_card(flow, def.appearance if def != null else null, lines[i].trim_prefix("• "))


func _flow(box: VBoxContainer) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 16)
	box.add_child(flow)
	return flow


func _card(flow: HFlowContainer, look: AppearanceDefinition, text: String) -> void:
	var card := UiTheme.panel(Color("d9f2ea") if look != null else UiTheme.PAPER_DIM, 12, 10)
	card.custom_minimum_size = Vector2(336, 268)
	flow.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	if look != null:
		var art := SpecimenArt.new()
		art.still = true
		art.show_turntable = false
		art.custom_minimum_size = Vector2(0, 150)
		art.appearance_id = look.id
		art.visual_variant = look.visual_variants[0]
		box.add_child(art)
	else:
		var q := UiTheme.label(box, "?", 96, Color(UiTheme.INK, 0.3), true)
		q.custom_minimum_size = Vector2(0, 150)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.label(box, text, 18, UiTheme.INK, false, true)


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
		"Longest hot streak: %d right calls" % int(s.get("best_streak", 0)),
		"Customer orders filled: %d" % int(s.get("orders_filled", 0)),
		"Best Daily Dig: $%d" % int(s.get("daily_best", 0)),
		"Reputation: %d" % p.reputation,
		"Research points: %d" % p.research_points,
		"Savings: $%d" % p.savings,
	])
