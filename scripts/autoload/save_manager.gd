extends Node
## Autoload "SaveManager": owns the permanent PlayerProfile and its file.

signal profile_loaded(warnings: PackedStringArray)
signal profile_changed

const SAVE_PATH := "user://profile.json"
## Automated test runs use a separate file so they never touch real progress.
const TEST_SAVE_PATH := "user://test_runs/profile.json"

var profile: PlayerProfile
var last_warnings: PackedStringArray = PackedStringArray()

var _store: ProfileStore


func _ready() -> void:
	_store = ProfileStore.new(TEST_SAVE_PATH if is_test_run() else SAVE_PATH)
	load_profile()


func save_path() -> String:
	return ProjectSettings.globalize_path(_store.path)


static func is_test_run() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.contains("gut_cmdln"):
			return true
	return false


func is_read_only() -> bool:
	return _store.read_only


func make_default_profile() -> PlayerProfile:
	var registry := Content.get_registry()
	return registry.new_profile()


func load_profile() -> void:
	var defaults := make_default_profile()
	var result := _store.load_profile(defaults)
	profile = result.profile
	last_warnings = result.warnings
	last_warnings.append_array(_sanitize(profile))
	for w in last_warnings:
		push_warning("[SaveManager] " + w)
	profile_loaded.emit(last_warnings)
	profile_changed.emit()


func save_profile() -> Error:
	var err := _store.save_profile(profile)
	if err != OK:
		push_error("[SaveManager] save failed: %s" % error_string(err))
	return err


## Wipes permanent progress (asks no questions; UI must confirm first).
func reset_profile() -> void:
	_store.delete_all()
	profile = make_default_profile()
	last_warnings = PackedStringArray()
	profile_changed.emit()


func notify_changed() -> void:
	profile_changed.emit()


## Drops references to content that no longer exists and grants starter tools
## that were added after the save was written.
func _sanitize(p: PlayerProfile) -> PackedStringArray:
	var w := PackedStringArray()
	var registry := Content.get_registry()
	for tool_id in p.owned_tools.duplicate():
		if registry.get_tool(StringName(tool_id)) == null:
			p.owned_tools.erase(tool_id)
			w.append("unknown tool '%s' removed from profile" % tool_id)
	for tool_id in registry.starting_tool_ids():
		p.grant_tool(tool_id)
	for tool_id: String in p.tool_stock.keys():
		if registry.get_tool(StringName(tool_id)) == null:
			p.tool_stock.erase(tool_id)
			w.append("unknown tool '%s' removed from tool stock" % tool_id)
	for market_id in p.unlocked_markets.duplicate():
		if registry.get_market(StringName(market_id)) == null:
			p.unlocked_markets.erase(market_id)
			w.append("unknown market '%s' removed from profile" % market_id)
	for market_id in registry.default_market_ids():
		if not p.unlocked_markets.has(market_id):
			p.unlocked_markets.append(market_id)
	return w
