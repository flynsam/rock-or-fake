extends Node
## Entry scene: swaps between the main menu, the market screen, the Workshop
## and the developer debug scene.

const MENU: PackedScene = preload("res://scenes/menu/MainMenu.tscn")
const MARKET: PackedScene = preload("res://scenes/market/MarketScreen.tscn")
const DEBUG_SCENE: PackedScene = preload("res://scenes/debug/DebugScene.tscn")
const WORKSHOP: PackedScene = preload("res://scenes/workshop/WorkshopScreen.tscn")
const COLLECTION: PackedScene = preload("res://scenes/collection/CollectionScreen.tscn")

var _screen: Node


func _ready() -> void:
	show_menu()


func show_menu() -> void:
	var menu := MENU.instantiate()
	menu.new_run_requested.connect(start_run)
	menu.daily_requested.connect(start_daily)
	menu.debug_requested.connect(show_debug)
	menu.workshop_requested.connect(show_workshop)
	menu.collection_requested.connect(show_collection)
	_swap(menu)


func start_run() -> void:
	_open_market(GameManager.start_new_run(), start_run)


func start_daily() -> void:
	_open_market(GameManager.start_daily(), start_daily)


func _open_market(session: RunSession, again: Callable) -> void:
	var screen := MARKET.instantiate()
	screen.daily_day = GameManager.daily_day
	screen.daily_scored = GameManager.daily_scored
	screen.bind(session)
	screen.play_again_requested.connect(again)
	screen.menu_requested.connect(func() -> void:
		GameManager.return_to_menu()
		show_menu())
	_swap(screen)


func show_workshop() -> void:
	var workshop := WORKSHOP.instantiate()
	workshop.back_requested.connect(show_menu)
	workshop.new_run_requested.connect(start_run)
	_swap(workshop)


func show_collection() -> void:
	var collection := COLLECTION.instantiate()
	collection.back_requested.connect(show_menu)
	_swap(collection)


func show_debug() -> void:
	var debug := DEBUG_SCENE.instantiate()
	_swap(debug)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _screen != null and _screen.name == &"DebugScene":
		show_menu()


func _swap(next: Node) -> void:
	var first := _screen == null
	if not first:
		_screen.queue_free()
	_screen = next
	add_child(next)
	if not first:
		add_child(ShutterWipe.new())
