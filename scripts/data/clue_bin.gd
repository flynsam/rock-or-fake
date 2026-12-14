class_name ClueBin
extends Resource
## Maps a raw observation to a qualitative, player-facing clue (GDD §5.1).
## NUMBER measurements: bins are checked in order; a value matches the first
## bin with observed <= max_value. The LAST bin catches everything above.
## BOOL / CATEGORY measurements: match_value must equal the observed value
## ("true"/"false" for BOOL).

@export var clue_id: StringName
@export_multiline var text: String
@export var max_value: float = 0.0
@export var match_value: String
