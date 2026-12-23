extends Control
## Main menu (GDD §16.3 #1): new run, Daily Dig, Workshop, Collection, sound,
## quit. A rock on the table changes every few seconds; drag to spin it.

signal new_run_requested
signal daily_requested
signal debug_requested
signal workshop_requested
signal collection_requested

var _sound_button: Button
var _art: SpecimenArt
var _pebble: Pebble
var _next_rock: float = 0.0
var _rock: int = 0


func _ready() -> void:
	theme = UiTheme.build(22)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var stall := StallBackdrop.new()
	stall.time_of_day = 1
	stall.table_line = 0.7
	add_child(stall)
	var logo := Logo3D.new()
	logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -700
	logo.offset_right = 700
	logo.offset_top = 175
	logo.offset_bottom = 515
	add_child(logo)
	var body := HBoxContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_top = 495
	body.offset_bottom = -20
	body.offset_left = 60
	body.offset_right = -60
	body.add_theme_constant_override("separation", 40)
	add_child(body)
	var p := SaveManager.profile

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(left)
	var talk := HBoxContainer.new()
	left.add_child(talk)
	_pebble = Pebble.new()
	talk.add_child(_pebble)
	var bubble := UiTheme.panel(UiTheme.PAPER, 14, 18)
	bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	talk.add_child(bubble)
	var words := UiTheme.label(bubble, _greeting(p), 20, UiTheme.INK, false, true)
	words.custom_minimum_size = Vector2(300, 0)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	body.add_child(box)
	var start := _add(box, "Open the stall", func() -> void: new_run_requested.emit(), UiTheme.SUN, 84)
	start.add_theme_font_size_override("font_size", 32)
	var day := DailyDig.today()
	var daily_text := "Daily Dig\nSame rocks for everyone, one scored try"
	if DailyDig.played(p, day):
		daily_text = "Daily Dig: $%d today\nPlay again for practice" % int(p.best_stats.get("daily_score", 0))
	elif DailyDig.day_streak(p, day) > 0:
		daily_text = "Daily Dig, day %d in a row\nOne scored try" % (DailyDig.day_streak(p, day) + 1)
	_add(box, daily_text, func() -> void: daily_requested.emit(), UiTheme.SKY, 76).name = "DailyButton"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	for b: Button in [_add(row, "Workshop", func() -> void: workshop_requested.emit()), _add(row, "Collection", func() -> void: collection_requested.emit())]:
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 14)
	box.add_child(small)
	_sound_button = _add(small, "", toggle_sound)
	_sound_button.name = "SoundButton"
	_update_sound_label()
	var last: Array[Button] = [_sound_button]
	if OS.is_debug_build():
		last.append(_add(small, "Debug", func() -> void: debug_requested.emit()))
	last.append(_add(small, "Quit", func() -> void: get_tree().quit()))
	for b in last:
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
	var stats := UiTheme.label(box, "Research %d   ·   Reputation %d   ·   Savings $%d" % [p.research_points, p.reputation, p.savings], 18, UiTheme.PAPER, true)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_art = SpecimenArt.new()
	_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art.idle_spin = 0.5
	body.add_child(_art)


func _process(delta: float) -> void:
	_next_rock -= delta
	if _next_rock <= 0.0 and _art.size.y > 10.0:
		_next_rock = 7.0
		var looks: Array = Content.get_registry().appearances.values()
		var look: AppearanceDefinition = looks[_rock % looks.size()]
		_rock += 1
		_art.show_look(look.id, look.visual_variants[0])
		_art.drop(520.0)


func _greeting(p: PlayerProfile) -> String:
	if int(p.best_stats.get("runs_started", 0)) == 0:
		return "Welcome to our rock appraisal business! We have a table and no qualifications."
	if int(p.best_stats.get("runs_completed", 0)) > 0:
		return "The boss is back! The flea market fears us. Mildly."
	return ["Ready for another honest day of guessing?", "I polished the table. With myself.", "Somebody out there is painting a pebble gold right now."].pick_random()


## Sound on/off, saved in the profile settings.
func toggle_sound() -> void:
	var p := SaveManager.profile
	p.settings["master_volume"] = 0.0 if Sfx.volume() > 0.0 else 1.0
	SaveManager.save_profile()
	_update_sound_label()


func _update_sound_label() -> void:
	_sound_button.text = "Sound: %s" % ("on" if Sfx.volume() > 0.0 else "off")


func _add(parent: Control, text: String, action: Callable, colour: Color = UiTheme.PAPER, height: int = 58) -> Button:
	var b := UiTheme.button(parent, text, action, colour, height)
	b.custom_minimum_size.x = 520
	return b
