class_name RngStreams
extends RefCounted
## Named random streams derived from one master seed.
## Each system draws from its own stream, so (for example) a damage roll can never
## shift which specimens are generated. Same seed => same results (GDD §22).

const GENERATION: StringName = &"generation"
const AUCTION: StringName = &"auction"
const DAMAGE: StringName = &"damage"
const OBSERVATION: StringName = &"observation"
const PERKS: StringName = &"perks"
## Tool upgrade rolls: allowance saver, free test, peek.
const UPGRADES: StringName = &"upgrades"
## Market twists and customer orders.
const EVENTS: StringName = &"events"

var master_seed: int

var _streams: Dictionary[StringName, RandomNumberGenerator] = {}


func _init(seed_value: int) -> void:
	master_seed = seed_value


func stream(stream_name: StringName) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var rng := RandomNumberGenerator.new()
		rng.seed = derive_seed(master_seed, stream_name)
		_streams[stream_name] = rng
	return _streams[stream_name]


static func derive_seed(base_seed: int, stream_name: StringName) -> int:
	return hash("%d:%s" % [base_seed, stream_name])
