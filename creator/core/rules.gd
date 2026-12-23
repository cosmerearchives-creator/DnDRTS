extends RefCounted
## Works out a unit's numbers from the choices made in the builder.

const Skills = preload("res://scripts/skills.gd")
const Perks = preload("res://scripts/perks.gd")
const Data = preload("res://scripts/data.gd")
const SCORES = [8,10,12,13,14,15]
# What a saved unit may hold. Anything else in an old one is left behind.
const KEYS = ["level","race","class","background","specialty","gear","scores","increases","attacks","name","look","show_weapon"]
var pack: Dictionary
var items := {}
var c := {"level":1,"race":"human","class":"fighter","background":"acolyte","specialty":"bulwark","gear":"blade",
	"scores":[15,14,13,12,10,8],"increases":[],"attacks":{},"name":""}
var unit

func _init(data: Dictionary):
	pack = data
	for entry in pack.entries:
		items[entry.id] = entry
	unit = preload("res://creator/core/unit_plan.gd").new(pack)

func casting(state):
	var job = items[state["class"]]
	return job.has("casting") and job.tiers[0]<=state.level

func options(kind: String, state: Dictionary) -> Array:
	if kind=="specialty":
		return Perks.for_class(state["class"]).map(specialty)
	return pack.entries.filter(func(e): return e.kind == kind and e.get("owner",state["class"]) == state["class"])

## A specialty as the pages show it.
func specialty(id: String) -> Dictionary:
	var row = Perks.SPECIAL[id]
	return {"id":id,"kind":"specialty","name":row[1],"sheet":row[2],"portrait":row[3],"detail":Perks.about(id)}

## The small tiles under a race, background or class.
func traits(entry: Dictionary) -> Array:
	return entry.traits if entry.has("traits") else [Perks.bonus(entry.id)]

func perks(state) -> Dictionary:
	return Perks.of(state.specialty,state.race,state.background)

func stages() -> Array:
	return pack.stages.filter(func(s): return s.id != "attacks" or casting(c))

## A new class brings its own first specialty and gear.
func settle(state):
	if Perks.SPECIAL.get(state.get("specialty"),[""])[0]!=state["class"]:
		state.specialty = Perks.for_class(state["class"])[0]
	if items.get(state.gear,{}).get("owner")!=state["class"]:
		state.gear = options("gear",state)[0].id

func improvement_slots(state) -> Array:
	return items[state["class"]].improvements.filter(func(n):return n<=state.level)

func point_budget(state):
	return 2*improvement_slots(state).size()

func allocations(state):
	var result = []
	var budget = point_budget(state)
	for key in state.get("increases",[]):
		var i = pack.attributes.find(key)
		if result.size()<budget and i>=0 and state.scores[i]+result.count(key)<20:
			result.append(key)
	return result

func calculate(state: Dictionary) -> Dictionary:
	settle(state)
	var job = items[state["class"]]
	var gear = items[state.gear]
	var level := int(state.level)
	var pb := Data.proficiency(level)
	var stats := {"Proficiency":pb}
	var mods := {}
	var issues := []
	var points = allocations(state)
	var left = point_budget(state)-points.size()
	if left:
		issues.append("Assign %d ability points in Review → Level." % left)
	for i in range(6):
		var key = pack.attributes[i]
		stats[key] = int(state.scores[i])+points.count(key)
		mods[key] = floori((stats[key] - 10) / 2.0)
	stats.HP = int(job.health[0] + (level - 1) * job.health[1] + level * mods.CON)
	# 30 is the usual pace.
	stats.Speed = 30
	var heavy: bool = gear.armor >= 16
	if heavy and stats.STR < 13:
		stats.Speed -= 10
	if job.id == "monk" and level >= 2:
		stats.Speed += 10 + 5*int(level>=6) + 5*int(level>=10) + 5*int(level>=14) + 5*int(level>=18)
	stats.AC = int(gear.armor) + (0 if heavy else mods.DEX)
	if job.has("defense"):
		stats.AC += mods[job.defense]
	var attack_mod: int = maxi(mods.STR,mods.DEX) if gear.ability == "best" else mods[gear.ability]
	stats.Attack = attack_mod + pb
	stats.Damage = attack_mod
	if job.has("casting"):
		stats["Spell attack"] = mods[job.casting] + pb
	issues.append_array(unit.issues(state))
	if state.name.strip_edges().is_empty():
		issues.append("Enter a name.")
	return {"stats":stats,"mods":mods,"issues":issues,"shown":shown(state,stats)}

## The numbers as they will be in the game, specialty and all. builds.gd does the same to the saved ones.
func shown(state,stats) -> Dictionary:
	var p = perks(state)
	var current = unit.current(state)
	var damage: int = int(items[state.gear].power)+stats.Damage
	var hit: int = stats.Attack
	if current:
		var attack = Skills.at(current,state["class"],int(state.level))
		if attack.shape!="weapon":
			damage = attack.damage if attack.damage>0 else Skills.average([Data.growth(int(state.level)),8])
			hit = stats["Spell attack"]
	return {"HP":roundi(stats.HP*(1.0+p.get("hp",0.0))),"AC":stats.AC+int(p.get("ac",0)),"Damage":maxi(1,damage),
		"To hit":"%+d" % (hit+int(p.get("hit",0))),"Speed":"%d%%" % roundi(stats.Speed/30.0*100*(1.0+p.get("speed",0.0)))}

## Whether a record is one of ours, or one from before specialties (srd.2014, version 2).
func known(record: Dictionary) -> bool:
	return [record.get("ruleset"),int(record.get("version",0))] in [[pack.id,int(pack.version)],["srd.2014",2]]

func compatible(record: Dictionary) -> bool:
	if not known(record) or not record.get("id") is String or not record.id.is_valid_identifier():
		return false
	var state = record.get("choices")
	if not state is Dictionary or typeof(state.get("level")) not in [TYPE_FLOAT, TYPE_INT] or state.level != int(state.level) or (state.level<1 or state.level>pack.max_level):
		return false
	if not state.get("increases",[]) is Array or state.get("increases",[]).size()>14:
		return false
	for key in state.get("increases",[]):
		if key not in pack.attributes:
			return false
	if not state.get("show_weapon",true) is bool:
		return false
	if state.has("specialty") and not (state.specialty is String and Perks.SPECIAL.has(state.specialty)):
		return false
	if not state.get("name") is String or state.name.length()>12000:
		return false
	for key in ["class","race","background","gear"]:
		if not state.get(key) is String or items.get(state[key],{}).get("kind") != key:
			return false
	if not state.get("scores") is Array or state.scores.size()!=6:
		return false
	for score in state.scores:
		if typeof(score) not in [TYPE_FLOAT, TYPE_INT] or int(score) not in SCORES or score != int(score) or state.scores.count(score) != 1:
			return false
	return unit.valid(state)
