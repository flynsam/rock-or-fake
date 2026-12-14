extends Control
## Main menu (GDD §16.3 #1): new run, Workshop, Collection, sound, quit.

signal new_run_requested
signal debug_requested
signal workshop_requested
signal collection_requested

var _sound_button: Button


func _ready() -> void:
	theme = UiTheme.build(24)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.background(self)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := Label.new()
	title.text = "ROCK OR FAKE"
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "A questionable geological appraisal business"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var p := SaveManager.profile
	var stats := Label.new()
	stats.text = "Research %d · Reputation %d · Savings $%d · Materials discovered %d" % [p.research_points, p.reputation, p.savings, p.discovered_materials.size()]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.modulate = Color(1, 1, 1, 0.7)
	box.add_child(stats)
	_add(box, "New run: Flea Market (3 markets)", func() -> void: new_run_requested.emit())
	_add(box, "Workshop (mastery, new tools, copies)", func() -> void: workshop_requested.emit())
	_add(box, "Collection & records", func() -> void: collection_requested.emit())
	_sound_button = _add(box, "", toggle_sound)
	_sound_button.name = "SoundButton"
	_update_sound_label()
	if OS.is_debug_build():
		_add(box, "Developer debug scene", func() -> void: debug_requested.emit())
	_add(box, "Quit", func() -> void: get_tree().quit())


## Sound on/off, saved in the profile settings.
func toggle_sound() -> void:
	var p := SaveManager.profile
	p.settings["master_volume"] = 0.0 if Sfx.volume() > 0.0 else 1.0
	SaveManager.save_profile()
	_update_sound_label()


func _update_sound_label() -> void:
	_sound_button.text = "Sound: %s" % ("on" if Sfx.volume() > 0.0 else "off")


func _add(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 60)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
