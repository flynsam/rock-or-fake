extends Node
## Autoload "GameManager": high-level app flow (GDD §17.3).
## Owns the current RunSession and saves permanent progress at checkpoints.
## A run is the 3-stage Flea Market run (D5).

enum AppState { BOOTING, MENU, IN_MARKET }

signal app_state_changed(state: AppState)
signal run_started(session: RunSession)

const DEFAULT_RUN: StringName = &"flea_run"

var app_state: AppState = AppState.BOOTING
var session: RunSession


func _ready() -> void:
	_set_state(AppState.MENU)


## Starts a new run. seed_value < 0 picks a random seed.
func start_new_run(seed_value: int = -1) -> RunSession:
	var registry := Content.get_registry()
	var plan := registry.get_run(DEFAULT_RUN)
	assert(plan != null, "default run missing from content")
	if seed_value < 0:
		seed_value = randi()
	session = RunSession.new(registry, SaveManager.profile, plan, seed_value)
	session.market_ended.connect(_on_market_ended)
	session.run_ended.connect(_on_run_ended)
	SaveManager.save_profile() # runs_started counter
	_set_state(AppState.IN_MARKET)
	run_started.emit(session)
	return session


func return_to_menu() -> void:
	SaveManager.save_profile()
	session = null
	_set_state(AppState.MENU)


func boot_status() -> Dictionary:
	return {
		"engine": Engine.get_version_info().get("string", "?"),
		"game_version": ProjectSettings.get_setting("application/config/version", "?"),
		"content_valid": Content.is_valid(),
		"content_errors": Content.errors,
		"save_warnings": SaveManager.last_warnings,
		"save_read_only": SaveManager.is_read_only(),
	}


func _on_market_ended(_summary: MarketSummary) -> void:
	# Checkpoint: research, reputation and discoveries are permanent (GDD §11.2, §19).
	SaveManager.save_profile()
	SaveManager.notify_changed()


func _on_run_ended(_summary: RunSummary) -> void:
	# Checkpoint: Savings and run counters.
	SaveManager.save_profile()
	SaveManager.notify_changed()


func _set_state(state: AppState) -> void:
	app_state = state
	app_state_changed.emit(state)
