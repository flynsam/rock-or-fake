class_name Observation
extends RefCounted
## One raw measurement result (GDD §5.3). HIDDEN: holds the raw observed
## value and internal strength. The player only ever sees clue_text.

var test_id: String
var tool_id: StringName
var measurement: ToolMeasurement
var property_id: StringName
var evidence_group: StringName
var observed_value: Variant
var bin_index: int
var clue_id: StringName
var clue_text: String
## Examination order on this specimen (1-based).
var sequence: int
## Internal log-likelihood ratio ln(P(clue|REAL) / P(clue|FAKE)) under the
## specimen's prior. Positive points to REAL. Never shown to the player.
var evidence_strength: float
## Expected information (nats) of this measurement under the specimen's prior.
## Within an evidence group only the most informative observation counts.
var information: float
## Reserved for future upgrades that hide raw results (always false today).
var is_hidden: bool = false
