extends GutTest


func test_same_seed_same_sequence() -> void:
	var a := RngStreams.new(1234)
	var b := RngStreams.new(1234)
	for i in 20:
		assert_eq(a.stream(RngStreams.GENERATION).randi(), b.stream(RngStreams.GENERATION).randi())


func test_streams_are_independent() -> void:
	var a := RngStreams.new(1234)
	var b := RngStreams.new(1234)
	# Draw heavily from DAMAGE on one side only; GENERATION must be unaffected.
	for i in 100:
		a.stream(RngStreams.DAMAGE).randf()
	for i in 20:
		assert_eq(a.stream(RngStreams.GENERATION).randi(), b.stream(RngStreams.GENERATION).randi())


func test_different_streams_differ() -> void:
	var s := RngStreams.new(5)
	assert_ne(s.stream(RngStreams.GENERATION).seed, s.stream(RngStreams.DAMAGE).seed)


func test_different_master_seeds_differ() -> void:
	assert_ne(RngStreams.derive_seed(1, RngStreams.GENERATION), RngStreams.derive_seed(2, RngStreams.GENERATION))
