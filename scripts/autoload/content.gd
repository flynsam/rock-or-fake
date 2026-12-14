extends Node
## Autoload "Content": the read-only registry of all definitions.
## Loaded lazily so other autoloads can depend on it regardless of order.

signal content_loaded(errors: PackedStringArray)

var errors: PackedStringArray = PackedStringArray()

var _registry: ContentRegistry


func _ready() -> void:
	get_registry()


func get_registry() -> ContentRegistry:
	if _registry == null:
		load_content()
	return _registry


func load_content(root: String = ContentRegistry.DEFAULT_ROOT) -> void:
	_registry = ContentRegistry.new()
	_registry.load_from(root)
	errors = _registry.validate()
	for e in errors:
		push_error("[Content] " + e)
	content_loaded.emit(errors)


func is_valid() -> bool:
	get_registry()
	return errors.is_empty()
