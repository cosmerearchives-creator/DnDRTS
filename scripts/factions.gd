extends RefCounted
## Factions: a name, a banner colour and up to eight saved units. Kept in one file, with the one chosen last.

const Rival = preload("res://scripts/rival.gd")
const MOST := 8
const NAME_LENGTH := 24
# Red belongs to the enemy.
const COLOURS := [Color("4a86ff"), Color("4fc45a"), Color("ffc93d"), Color("a45cff"), Color("2fd0c8"), Color("e8ecf2")]

static var path := "user://factions.json"


## {"factions": [{"id", "name", "colour", "units"}], "chosen": id, "level": how well the others play, "rivals": how many there are besides the warchief}. Anything damaged is left out.
static func load_all() -> Dictionary:
	var out := {"factions": [], "chosen": "", "level": "normal", "rivals": 1, "water": false}
	var parser := JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return out
	out.chosen = str(parser.data.get("chosen", ""))
	if Rival.LEVELS.has(parser.data.get("level")):
		out.level = parser.data.level
	out.water = parser.data.get("water") == true
	var rivals = parser.data.get("rivals", 1)
	out.rivals = clampi(int(rivals), 0, 2) if rivals is float or rivals is int else 1
	var rows = parser.data.get("factions")
	for row in rows if rows is Array else []:
		if not row is Dictionary or not row.get("id") is String or not row.get("units") is Array:
			continue
		var colour = row.get("colour", 0)
		out.factions.append({"id": row.id, "name": str(row.get("name", "")).left(NAME_LENGTH),
			"colour": clampi(int(colour), 0, COLOURS.size() - 1) if colour is float or colour is int else 0,
			"units": row.units.filter(func(u): return u is String).slice(0, MOST)})
	return out


static func store(all: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(all, "\t")):
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func create(number: int) -> Dictionary:
	return {"id": "faction_" + Crypto.new().generate_random_bytes(8).hex_encode(), "name": "", "colour": number % COLOURS.size(), "units": []}


## The saved units a match offers: a faction's own, or everyone without one.
static func roster(faction: Dictionary, library: Dictionary) -> Dictionary:
	if faction.is_empty():
		return library.duplicate()
	var out := {}
	for id in faction.units:
		if library.has(id):
			out[id] = library[id]
	return out


## Takes a deleted unit out of every faction.
static func forget(unit: String) -> void:
	var all := load_all()
	if all.factions.any(func(f): return unit in f.units):
		for f in all.factions:
			f.units.erase(unit)
		store(all)
