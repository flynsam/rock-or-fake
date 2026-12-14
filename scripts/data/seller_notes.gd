class_name SellerNotes
extends Resource
## Flavour text sellers attach to auction lots (GDD §8.2). Picked WITHOUT
## looking at the specimen's identity, so a note never carries hidden
## information. Placeholders: {claim} = the claimed specimen name.

@export var notes: PackedStringArray = PackedStringArray()


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if notes.is_empty():
		errors.append("seller notes: no notes")
	for n in notes:
		var lower := n.to_lower()
		for w in ContentRegistry.FORBIDDEN_CLUE_WORDS:
			# Sellers may say "real"/"genuine" (they are sellers!), but no note may
			# be identity-dependent; only the verdict words that would read as
			# the GAME's verdict are blocked.
			if w == "fake" and lower.contains(w):
				errors.append("seller note uses 'fake': %s" % n)
	return errors
