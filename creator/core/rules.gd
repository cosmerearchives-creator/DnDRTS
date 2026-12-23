extends RefCounted
## What a unit is made of, and the numbers it goes into the game with.

const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Data = preload("res://scripts/data.gd")
const Builds = preload("res://scripts/builds.gd")
const LEVEL := 20   # every unit can be trained all the way
# What a saved unit may hold. Anything else in an old one is left behind.
const KEYS = ["class","specialty","race","background","gear","focus","attacks","name","look","show_weapon"]
# Saved units this version can open: ours, and those from before focuses and specialties.
const KNOWN = [["dndrts",4],["dndrts",3],["srd.2014",2]]
var pack: Dictionary
var items := {}
var attacks := {}     # spell id -> {"id", "name", "tier", "classes"}
var c := {"class":"fighter","specialty":"bulwark","race":"human","background":"acolyte","gear":"blade","focus":"balanced","attacks":{},"name":""}

func _init(data: Dictionary):
	pack = data
	for entry in pack.entries:
		items[entry.id] = entry
	for entry in pack.unit_attacks:
		attacks[entry.id] = entry.merged({"name":Skills.title(entry.id)})
	settle()

func options(kind: String) -> Array:
	match kind:
		"specialty":
			return Perks.for_class(c["class"]).map(func(id): return {"id":id,"name":Perks.SPECIAL[id][1],"sheet":Perks.SPECIAL[id][2],"portrait":Perks.SPECIAL[id][3],"detail":Perks.about(id)})
		"focus":
			return Perks.FOCUS.keys().map(func(id): return {"id":id,"name":Perks.FOCUS[id][0],"detail":Perks.fill(Perks.FOCUS[id][2],Perks.FOCUS[id][1])})
		"gear":
			return pack.entries.filter(func(e): return e.kind=="gear" and e.owner==c["class"]).map(func(e): return e.merged({"detail":Perks.fill(e.detail,Perks.KIT.get(e.id,{}))},true))
	return pack.entries.filter(func(e): return e.kind==kind)

func title() -> String:
	return c.name.strip_edges() if c.name.strip_edges() else Perks.title(c.specialty)

## A new class brings its own specialty, gear and spells.
func settle():
	if Perks.SPECIAL.get(c.specialty,[""])[0]!=c["class"]:
		c.specialty = Perks.for_class(c["class"])[0]
	if items.get(c.gear,{}).get("owner")!=c["class"]:
		c.gear = options("gear")[0].id
	for step in tiers():
		if not chosen(step):
			choose(step,suggest(step))

## Spell tiers of the class: the level each begins at and the spells to choose from.
func tiers(job: String = c["class"]) -> Array:
	var out = []
	for i in items[job].get("tiers",[]).size():
		out.append({"level":int(items[job].tiers[i]),"pool":attacks.values().filter(func(a): return job in a.classes and a.tier==i+1)})
	return out

func chosen(step) -> String:
	return c.attacks.get(c["class"],{}).get(str(step.level),"")

func choose(step,id):
	if not c.attacks.has(c["class"]):
		c.attacks[c["class"]] = {}
	c.attacks[c["class"]][str(step.level)] = id

## The spell that does the most damage for its time, preferring to keep a distance.
func suggest(step) -> String:
	var best = step.pool[0].id
	var most := 0.0
	for a in step.pool:
		var s = Skills.at(a.id,c["class"],step.level)
		var worth: float = s.damage*(s.count if s.shape=="bolts" else 1)*(1.6 if s.r>0.0 or s.shape in ["cone","burst","blast"] else 1.0)*(0.5 if s.range<4.0 else 1.0)/s.every
		if worth>most:
			most = worth
			best = a.id
	return best

func progression() -> Array:
	return tiers().map(func(step): return {"level":step.level,"attack":chosen(step)})

func roll():
	for key in ["class","race","background","focus"]:
		c[key] = options(key).pick_random().id
	c.specialty = options("specialty").pick_random().id
	c.gear = options("gear").pick_random().id
	for step in tiers():
		choose(step,step.pool.pick_random().id)

## The numbers saved with the unit, before specialty, race, background, focus and gear bonuses.
func stats() -> Dictionary:
	var job = items[c["class"]]
	var gear = items[c.gear]
	var skill := Data.proficiency(LEVEL)
	return {"Proficiency":skill,"HP":int(job.health[0]+(LEVEL-1)*job.health[1]+LEVEL*job.grit),
		"AC":int(gear.armor+(0 if gear.armor>=16 else job.dodge)),"Speed":int(job.pace),
		"Attack":int(job.weapon)+skill,"Damage":int(job.weapon),"Spell attack":int(job.spell)+skill}

## The numbers a fully trained unit really has, asked from the game itself.
func shown() -> Dictionary:
	var build = Builds.parse({"format":"character-creator-rts-unit","schema":1,"stats":stats(),
		"unit":{"id":"shown","choices":c.merged({"level":LEVEL}),"progression":progression()}}).build
	var s = Builds.stats(build,LEVEL)
	var more: float = 1.0+build.perks.get("power",0.0)
	var weapon: bool = s.skill.is_empty() or s.skill.shape=="weapon"
	var damage: int = roundi((Skills.average(s.dice)+s.mod if weapon else s.skill.damage)*more)
	var times: int = s.attacks if weapon else (int(s.skill.count) if s.skill.shape=="bolts" else 1)
	return {"Health":str(s.hp),"Armor":str(s.ac),"Damage":("%d × %d" % [times,damage] if times>1 else str(damage)) if damage else "None",
		"Speed":"%d%%" % roundi(s.speed/2.2*100),"To hit":"%+d" % (s.hit if weapon else s.spell_hit)}

## Puts a saved unit's choices in, or returns false when it cannot be read.
func open(record: Dictionary) -> bool:
	if record.get("schema")!=1 or record.get("mode")!="rts" or not [record.get("ruleset"),int(record.get("version",0))] in KNOWN:
		return false
	if not record.get("id") is String or not record.id.is_valid_identifier() or not record.get("choices") is Dictionary:
		return false
	var state = record.choices
	for key in ["class","race","background","gear"]:
		if not state.get(key) is String or items.get(state[key],{}).get("kind")!=key:
			return false
	if state.has("specialty") and not (state.specialty is String and Perks.SPECIAL.has(state.specialty)):
		return false
	if state.has("focus") and not (state.focus is String and Perks.FOCUS.has(state.focus)):
		return false
	if not state.get("name") is String or state.name.length()>12000 or not state.get("show_weapon",true) is bool or not state.get("look",{}) is Dictionary:
		return false
	if not state.get("attacks") is Dictionary:
		return false
	for job in state.attacks:
		if not items.get(job,{}).get("kind")=="class" or not state.attacks[job] is Dictionary:
			return false
		for key in state.attacks[job]:
			var id = state.attacks[job][key]
			if not id is String or not tiers(job).any(func(step): return str(step.level)==key and attacks.get(id) in step.pool):
				return false
	for key in KEYS:
		if state.has(key):
			c[key] = state[key].duplicate(true) if state[key] is Dictionary else state[key]
	settle()
	return true
