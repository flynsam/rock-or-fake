extends GutTest
## File-level persistence: permanent progress survives "restarts" and bad files.

const TEST_PATH := "user://test_saves/profile.json"

var store: ProfileStore
var defaults: PlayerProfile


func before_each() -> void:
	store = ProfileStore.new(TEST_PATH)
	store.delete_all()
	var tools: Array[String] = ["screwdriver"]
	var markets: Array[String] = ["flea_market"]
	defaults = PlayerProfile.create_default(tools, markets)


func after_each() -> void:
	store.delete_all()


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_no_save_gives_defaults() -> void:
	var result := store.load_profile(defaults)
	assert_eq(SaveCodec.encode(result.profile), SaveCodec.encode(defaults))
	assert_false(store.has_any_save())


func test_saved_progress_survives_a_new_store_instance() -> void:
	var p := defaults.clone()
	p.grant_tool("magnifier")
	p.add_research_points(25)
	assert_eq(store.save_profile(p), OK)
	# Simulate a restart: brand-new store object reading the same file.
	var reloaded := ProfileStore.new(TEST_PATH).load_profile(defaults)
	assert_true(reloaded.parsed_ok)
	assert_true(reloaded.profile.owns_tool("magnifier"))
	assert_eq(reloaded.profile.research_points, 25)
	assert_false(FileAccess.file_exists(store.tmp_path()), "temp file is cleaned up")


func test_second_save_keeps_backup_of_previous() -> void:
	var p := defaults.clone()
	p.research_points = 1
	store.save_profile(p)
	p.research_points = 2
	store.save_profile(p)
	assert_true(FileAccess.file_exists(store.backup_path()))
	var backup := SaveCodec.decode_json(FileAccess.get_file_as_string(store.backup_path()), defaults)
	assert_eq(backup.profile.research_points, 1)


func test_corrupt_main_file_recovers_from_backup() -> void:
	var p := defaults.clone()
	p.research_points = 10
	store.save_profile(p)
	p.research_points = 20
	store.save_profile(p)
	_write(TEST_PATH, "{ this is not json")
	var result := store.load_profile(defaults)
	assert_true(result.parsed_ok)
	assert_eq(result.profile.research_points, 10)
	assert_string_contains("\n".join(result.warnings), "recovered from")


func test_interrupted_save_recovers_from_tmp() -> void:
	var p := defaults.clone()
	p.research_points = 33
	_write(store.tmp_path(), SaveCodec.to_json(p))
	var result := store.load_profile(defaults)
	assert_eq(result.profile.research_points, 33)


func test_everything_corrupt_gives_defaults() -> void:
	_write(TEST_PATH, "garbage")
	_write(store.backup_path(), "more garbage")
	var result := store.load_profile(defaults)
	assert_false(result.parsed_ok)
	assert_eq(SaveCodec.encode(result.profile), SaveCodec.encode(defaults))
	assert_gt(result.warnings.size(), 0)


func test_newer_version_save_is_never_overwritten() -> void:
	var future := '{"save_version": 999, "research_points": 500}'
	_write(TEST_PATH, future)
	var result := store.load_profile(defaults)
	assert_true(store.read_only)
	assert_true(result.is_newer_version)
	assert_eq(store.save_profile(defaults), ERR_UNAVAILABLE)
	assert_eq(FileAccess.get_file_as_string(TEST_PATH), future)


func test_delete_all_removes_files() -> void:
	store.save_profile(defaults)
	store.save_profile(defaults)
	store.delete_all()
	assert_false(store.has_any_save())
