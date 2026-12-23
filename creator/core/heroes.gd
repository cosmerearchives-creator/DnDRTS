extends RefCounted
## Saved units: making the record that is stored, and reading one back.

const Rules = preload("res://creator/core/rules.gd")
const FIRST = ["Mira","Kael","Orin","Vey","Nessa","Bryn","Eris","Tarin"]
const LAST = ["Ashford","Vale","Stonebrook","Dusk","Reed","Stormwatch","Calder"]

static func new_id():
	return "hero_" + Crypto.new().generate_random_bytes(10).hex_encode()

static func roll_name():
	return FIRST.pick_random() + " " + LAST.pick_random()

# status: "complete" once saved, "draft" when only kept on leaving.
static func make(rules,id,status):
	return {"schema":1,"ruleset":rules.pack.id,"version":rules.pack.version,"id":id,
		"choices":rules.c.duplicate(true).merged({"level":Rules.LEVEL},true),"name":rules.title(),
		"status":status,"modified":int(Time.get_unix_time_from_system()),
		"mode":"rts","progression":rules.progression()}

## The rules with a saved unit's choices in them, or null when it cannot be read.
static func restore(record,pack):
	if pack.is_empty():
		return null
	var rules = Rules.new(pack)
	return rules if rules.open(record) else null
