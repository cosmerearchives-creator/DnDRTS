extends RefCounted
## Units made in the Character Creator. Reads its "RTS ZIP" export: unit.json, portrait.png and character.png.

const Data = preload("res://scripts/data.gd")
const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Gear = preload("res://scripts/gear.gd")
const FOLDER := "user://builds"
const MOST_BYTES := 20000000
const DIE := {"barbarian": 12, "fighter": 10, "paladin": 10, "ranger": 10, "bard": 8, "cleric": 8, "druid": 8, "monk": 8, "rogue": 8, "warlock": 8, "sorcerer": 6, "wizard": 6}
# The gear of units from before version 5: name, damage, reach in cells, damage type. Newer ones use gear.gd.
const GEAR := {
	"blade": ["Longsword", 5, 1.3, "slash"], "great": ["Greatsword", 7, 1.3, "slash"], "bow": ["Longbow", 5, 7.5, "pierce"],
	"staff": ["Quarterstaff", 5, 1.3, "crush"], "knife": ["Dagger", 3, 1.3, "pierce"],
	"barbarian_kit0": ["Greataxe", 7, 1.3, "slash"], "barbarian_kit1": ["Handaxe", 4, 1.3, "slash"],
	"bard_kit0": ["Rapier", 5, 1.3, "pierce"], "bard_kit1": ["Shortbow", 4, 6.0, "pierce"],
	"cleric_kit0": ["Mace", 4, 1.3, "crush"], "cleric_kit1": ["Light crossbow", 5, 6.0, "pierce"],
	"druid_kit0": ["Club", 3, 1.3, "crush"], "druid_kit1": ["Scimitar", 4, 1.3, "slash"],
	"monk_kit0": ["Quarterstaff", 5, 1.3, "crush"], "monk_kit1": ["Shortsword", 4, 1.3, "pierce"],
	"paladin_kit0": ["Sword", 5, 1.3, "slash"], "paladin_kit1": ["Maul", 7, 1.3, "crush"],
	"ranger_kit0": ["Longbow", 5, 7.5, "pierce"], "ranger_kit1": ["Shortswords", 4, 1.3, "pierce"],
	"rogue_kit0": ["Rapier", 5, 1.3, "pierce"], "rogue_kit1": ["Shortbow", 4, 6.0, "pierce"],
	"sorcerer_kit0": ["Quarterstaff", 5, 1.3, "crush"], "sorcerer_kit1": ["Dagger", 3, 1.3, "pierce"],
	"warlock_kit0": ["Shortbow", 4, 6.0, "pierce"], "warlock_kit1": ["Dagger", 3, 1.3, "pierce"],
}


## All saved builds by id. The first time, the ones that come with the game are added.
static func load_all(folder: String = FOLDER) -> Dictionary:
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)
		for f in DirAccess.get_files_at("res://builds"):
			if f.ends_with(".zip"):
				_copy("res://builds/" + f, folder + "/" + f)
	var found := {}
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".zip"):
			var r := read(folder + "/" + f)
			if r.error == "":
				found[r.build.id] = r.build
	return found


static func _copy(from: String, to: String) -> bool:
	var file := FileAccess.open(from, FileAccess.READ)
	if file == null or file.get_length() > MOST_BYTES:
		return false
	var bytes := file.get_buffer(file.get_length())
	var out := FileAccess.open(to, FileAccess.WRITE)
	return out != null and not bytes.is_empty() and out.store_buffer(bytes)


## Takes a file the player picked. Returns {"error", "build"}.
static func add(path: String, folder: String = FOLDER) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(folder)
	var temp := folder + "/incoming.tmp"
	if not _copy(path, temp):
		return {"error": "Could not open that file"}
	var r := read(temp)
	if r.error == "":
		DirAccess.rename_absolute(temp, folder + "/" + r.build.id + ".zip")
	else:
		DirAccess.remove_absolute(temp)
	return r


static func remove(id: String, folder: String = FOLDER) -> void:
	DirAccess.remove_absolute(folder + "/" + id + ".zip")


static func read(path: String) -> Dictionary:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {"error": "That is not a ZIP from the Character Creator"}
	var names := zip.get_files()
	if not "unit.json" in names:
		zip.close()
		return {"error": "No unit.json in that ZIP: use Save RTS ZIP"}
	var parser := JSON.new()
	var good := parser.parse(zip.read_file("unit.json").get_string_from_utf8()) == OK
	var r := parse(parser.data) if good else {"error": "unit.json is damaged"}
	if r.error == "" and "portrait.png" in names:
		var image := Image.new()
		if image.load_png_from_buffer(zip.read_file("portrait.png")) == OK:
			image.resize(160, 160, Image.INTERPOLATE_LANCZOS)
			r.build.portrait = ImageTexture.create_from_image(image)
	zip.close()
	return r


static func _dict(d, key: String) -> Dictionary:
	return d[key] if d is Dictionary and d.get(key) is Dictionary else {}


static func _num(d: Dictionary, key: String, otherwise: float) -> float:
	return float(d[key]) if d.get(key) is float or d.get(key) is int else otherwise


## Turns the export into what the game needs. The numbers are worked back to a per-level rule.
static func parse(data) -> Dictionary:
	if not data is Dictionary or data.get("format") != "character-creator-rts-unit" or data.get("schema") != 1:
		return {"error": "That file is not an RTS unit from the Character Creator"}
	var unit := _dict(data, "unit")
	var picks := _dict(unit, "choices")
	var s := _dict(data, "stats")
	var id := str(unit.get("id", ""))
	var kind := str(picks.get("class", ""))
	if not id.is_valid_identifier() or id.length() > 80:
		return {"error": "That unit has no usable id"}
	if not Data.CLASSES.has(kind):
		return {"error": "Unknown class: " + kind.left(30)}
	var level := clampi(int(_num(picks, "level", 1)), 1, Data.MAX_LEVEL)
	var die: int = DIE[kind]
	var average := floori(die / 2.0) + 1
	var wears = Gear.tidy(picks.gear, kind) if picks.get("gear") is Dictionary else null
	var gear := str(picks.get("gear", "")) if wears == null else ""
	var plan: Array = []
	var unknown: Array = []
	if unit.get("progression") is Array:
		for step in unit.progression:
			if step is Dictionary:
				var attack := str(step.get("attack", ""))
				if Skills.ROWS.has(attack) or Skills.MARTIAL.has(attack):
					plan.append({"level": int(_num(step, "level", 1)), "skill": attack})
				elif attack != "":
					unknown.append(attack)
	plan.sort_custom(func(a, b): return a.level < b.level)
	# Units saved before specialties existed have none, and fight as they always did.
	var special := str(picks.get("specialty", ""))
	var perks := {}
	if Perks.SPECIAL.has(special) and Perks.SPECIAL[special][0] == kind:
		perks = Perks.of(special, str(picks.get("race", "")), str(picks.get("background", "")), str(picks.get("focus", "")), gear if wears == null else wears)
	else:
		special = ""
		if wears != null:
			perks = Gear.bonus(wears)
	# Physical, magical, tenacity. The armor of older units is a number from 10 up.
	var guard: Array = Data.CLASSES[kind].nature.duplicate()
	if wears == null:
		guard[0] += clampf((_num(s, "AC", 10) - 10) * 0.05, 0.0, 0.45)
	var g: Array = GEAR.get(gear, GEAR.knife)
	if wears != null:
		var row: Array = Gear.ITEMS[wears.main]
		g = [row[0], row[7], row[8], row[6]]
	return {"error": "", "build": {
		"special": special, "perks": perks,
		"id": id, "name": str(unit.get("name", "Unnamed")).strip_edges().left(40), "kind": kind, "max_level": level,
		"die": die, "average": average, "hp_level": (_num(s, "HP", die + (level - 1) * average) - die - (level - 1) * average) / level,
		"guard": guard, "mod": int(_num(s, "Damage", 3)),
		"speed": clampf(_num(s, "Speed", 30), 10, 80), "weapon": g, "gear": wears if wears != null else {},
		"plan": plan, "unknown": unknown, "portrait": null}}


static func skill_at(b: Dictionary, level: int) -> String:
	var now := ""
	for step in b.plan:
		if step.level <= level:
			now = step.skill
	return now


static func stats(b: Dictionary, level: int) -> Dictionary:
	var g: Array = b.weapon
	var id := skill_at(b, level)
	var p: Dictionary = b.perks
	var out := {"hp": maxi(1, roundi(b.die + (level - 1) * b.average + level * b.hp_level)), "guard": [], "type": g[3], "dice": [0, 0], "mod": g[1] + b.mod,
		"attacks": Data.attacks(b.kind, level) if b.kind in ["barbarian", "fighter", "monk", "paladin", "ranger"] else 1,
		"range": g[2], "speed": 2.2 * b.speed / 30.0, "xp": 50 * level, "weapon": g[0], "skill": {}, "every": Data.ROUND, "technique": {}}
	if id == "":
		out.technique = Skills.technique(b.kind, level)
	elif Skills.MARTIAL.has(id):
		out.technique = Skills.martial(id, level)
	else:
		var s := Skills.at(id, b.kind, level)
		out.skill = s
		if s.range > 0.0:
			out.range = s.range
		if s.damage > 0 or s.kill > 0:
			out.every = s.every
	out.hp = roundi(out.hp * (1.0 + p.get("hp", 0.0)))
	for i in 3:
		out.guard.append(clampf(b.guard[i] + p.get(["phys", "magic", "tenacity"][i], 0.0), 0.0, Data.MOST_RESIST))
	out.speed *= 1.0 + p.get("speed", 0.0)
	if out.range > 2.0:
		out.range += p.get("range", 0.0)
	return out
