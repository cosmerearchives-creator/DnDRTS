extends RefCounted

var pack: Dictionary
var items := {}
var c := {"level":1,"race":"human","class":"fighter","background":"acolyte","gear":"blade","style":"defense",
	"scores":[15,14,13,12,10,8],"skills":[],"cantrips":[],"prepared":[],"name":"","appearance":"","story":"","alignment":"","picks":{},"feats":{}}

var unit = null

func _init(data: Dictionary, is_unit := false):
	pack = data
	for entry in pack.entries:
		items[entry.id] = entry
	if is_unit:
		unit = preload("res://creator/core/unit_plan.gd").new(pack,items)
		c.attacks = {}

func casting(state):
	var job = items[state["class"]]
	return job.has("casting") and not job.slots[int(state.level)-1].is_empty()

func skill_count(state):
	return int(items[state["class"]].get("skill_count",2))

func cantrip_count(state):
	return int(items[state["class"]].cantrips[int(state.level)-1])

func spell_label(state):
	return "Known" if items[state["class"]].has("known") else "Prepared"

func options(kind: String, state: Dictionary) -> Array:
	var job = state["class"]
	return pack.entries.filter(func(e): return e.kind == kind and not e.get("legacy",false) and e.get("owner",job) == job and job in e.get("classes",[job]))

func stages() -> Array:
	var result = pack.stages.filter(func(s): return s.id != "spells" or casting(c))
	if unit:
		for i in result.size():
			if result[i].id=="spells":
				result[i] = {"id":"attacks","name":"Primary Attack"}
	return result

func languages(state):
	var result = items[state.race].languages.duplicate()
	for language in items[state.background].languages + items[state["class"]].get("languages",[]) + active_path(state).get("languages",[]):
		if language not in result:
			result.append(language)
	return result

func granted(state):
	var result = items[state.background].skills.duplicate()
	for skill in items[state.race].get("skills",[]):
		if skill not in result:
			result.append(skill)
	return result

func skills_for(state: Dictionary) -> Array:
	var fixed = granted(state)
	return items[state["class"]].skills.filter(func(s): return s not in fixed)

func book(level: int, state = c) -> Array:
	var job = items[state["class"]]
	var spells := options("spell",state).filter(func(s): return s.tier > 0 and s.tier <= job.slots[level-1].size())
	if job.id!="wizard":
		return spells
	# Preserve the original ten starter spells, then add two per level.
	var result = spells.slice(0,mini(10,4+2*level))
	for current in range(4,level+1):
		var tier = job.slots[current-1].size()
		var additions = spells.filter(func(s):return s.tier==tier and s not in result)
		result.append_array(additions.slice(0,2))
	return result

# A saved path from another class stays stored and the class falls back to its first path.
func path(state) -> Dictionary:
	var saved = items.get(state.get("subclass",""),{})
	if saved.get("kind")=="subclass" and saved.owner==state["class"]:
		return saved
	var available = options("subclass",state)
	return available[0] if available.size() else {}

func active_path(state) -> Dictionary:
	var chosen = path(state)
	return chosen if chosen.size() and state.level>=chosen.level else {}

func improvement_slots(state) -> Array:
	return items[state["class"]].improvements.filter(func(n):return n<=state.level).map(func(n):return str(int(n)))

# Feats are stored by the improvement level they replace.
func feats(state) -> Dictionary:
	var result = {}
	for slot in improvement_slots(state):
		var id = state.get("feats",{}).get(slot,"")
		if items.has(id) and id not in result.values():
			result[slot] = id
	return result

func effect(state,key) -> int:
	var total := int(active_path(state).get("effects",{}).get(key,0))
	for id in feats(state).values():
		total += int(items[id].get("effects",{}).get(key,0))
	return total

func feat_block(state,id,stats) -> String:
	var needs = items[id].get("requires",{})
	if needs.has("casting") and not casting(state):
		return "Needs spells"
	for key in pack.attributes:
		if needs.has(key) and stats[key]<needs[key]:
			return "Needs %s %d" % [key,needs[key]]
	return ""

# Prefer a slot with no points spent on it. Returns the slot used.
func add_feat(state,id) -> String:
	var taken = feats(state)
	var open = improvement_slots(state).filter(func(slot):return not taken.has(slot))
	if open.is_empty() or id in taken.values():
		return ""
	var used = ceili(allocations(state).size()/2.0)
	var slot = open[mini(used,open.size()-1)]
	if not state.has("feats"):
		state.feats = {}
	state.feats[slot] = id
	return slot

func remove_feat(state,id):
	for slot in state.get("feats",{}).keys():
		if state.feats[slot]==id:
			state.feats.erase(slot)

func groups(state) -> Array:
	return pack.get("choices",[]).filter(func(g):
		return g["class"]==state["class"] and quota(state,g)>0 and (not g.has("path") or active_path(state).get("id")==g.path))

func quota(state,group) -> int:
	var result := 0
	for key in group.counts:
		if int(key)<=state.level:
			result = maxi(result,int(group.counts[key]))
	return result

func stored(state,group) -> Array:
	return [state.style] if group.id=="style" else state.get("picks",{}).get(group.id,[])

func choice_ids(state,group) -> Array:
	match group.get("source",""):
		"trained":
			return trained_skills(state)
		"untrained":
			return pack.skills.keys().filter(func(skill):return skill not in base_skills(state))
	return group.options

# An empty string means that the choice is available.
func choice_block(state,group,id) -> String:
	if id not in choice_ids(state,group):
		return "Not trained" if group.get("source")=="trained" else "Already trained"
	if group.id=="extra_style" and id==state.style:
		return "Already known"
	if not items.has(id):
		return ""
	var needs = items[id].get("requires",{})
	if state.level<needs.get("level",1):
		return "Needs level %d" % needs.level
	if needs.has("pact") and needs.pact not in state.get("picks",{}).get("pact",[]):
		return "Needs " + items[needs.pact].name
	if needs.has("cantrip") and needs.cantrip not in state.cantrips:
		return "Needs cantrip"
	return ""

# Blocked and excess picks stay stored so that a level change can restore them.
func picks(state,group) -> Array:
	return stored(state,group).filter(func(id):return choice_block(state,group,id).is_empty()).slice(0,quota(state,group))

func open_picks(state,group) -> int:
	var available = choice_ids(state,group).filter(func(id):return choice_block(state,group,id).is_empty())
	return mini(quota(state,group),available.size())-picks(state,group).size()

func pick_name(id) -> String:
	return items[id].name if items.has(id) else id

func choice_lines(state) -> Array:
	var result = []
	var current = active_path(state)
	if current.size():
		result.append("%s · %s · %s" % [items[state["class"]].path_title,current.name,current.detail])
	for group in groups(state):
		var chosen = picks(state,group)
		if chosen.size():
			result.append(group.name + " · " + ", ".join(chosen.map(pick_name)))
	for id in feats(state).values():
		result.append("Feat · %s · %s" % [items[id].name,items[id].detail])
	return result

# Stable identifiers for other programs that read a character record.
func tag_ids(state) -> Array:
	var result = ["race."+state.race,"background."+state.background,"class."+state["class"]]
	var current = active_path(state)
	if current.size():
		result.append(current.id)
	for group in groups(state):
		for id in picks(state,group):
			result.append(group.id + "." + id.get_slice(".",id.get_slice_count(".")-1).to_snake_case().replace(" ","_"))
	return result + feats(state).values()

func tag_names(state) -> Array:
	var result = [items[state.race].name,items[state.background].name,items[state["class"]].name]
	var current = active_path(state)
	if current.size():
		result.append(current.name)
	for group in groups(state):
		for id in picks(state,group):
			result.append(pick_name(id) + (" expertise" if group.id=="expertise" else ""))
	return result + feats(state).values().map(pick_name)

func base_skills(state) -> Array:
	var result = granted(state)
	for skill in state.skills:
		if skill in skills_for(state) and skill not in result:
			result.append(skill)
	return result

func trained_skills(state) -> Array:
	var result = base_skills(state)
	for group in groups(state):
		if group.get("source")=="trained":
			continue
		for id in picks(state,group):
			for skill in [id] if group.get("source")=="untrained" else items[id].get("skills",[]):
				if skill not in result:
					result.append(skill)
	return result

func point_budget(state):
	return 2*(improvement_slots(state).size()-feats(state).size())

func allocations(state):
	var result = []
	var race = items[state.race]
	var budget = point_budget(state)
	for key in state.get("increases",[]):
		var i = pack.attributes.find(key)
		if result.size()<budget and i>=0 and state.scores[i]+race.bonus[i]+effect(state,key)+result.count(key)<20:
			result.append(key)
	return result

func tags(state,level):
	var job = items[state["class"]]
	var result = job.progression[level-1].duplicate()
	if level<=3 and job.unlocks.has(str(level)):
		result.push_front(job.unlocks[str(level)].get_slice(" · ",0))
	var chosen = path(state)
	if chosen.size():
		if level==chosen.level:
			result.append(chosen.name)
		for feature in chosen.features:
			if level==int(feature.level):
				result.append(feature.name)
	if state.race=="tiefling" and level in [3,5]:
		result.append("Hellish Rebuke" if level==3 else "Darkness")
	if state.race=="dragonborn" and level in [6,11,16]:
		result.append("Breath weapon %dd6" % (3+[6,11,16].find(level)))
	return result.reduce(func(a,x):
		if x not in a:
			a.append(x)
		return a,[])

func tag_text(state,level,tag) -> String:
	for feature in path(state).get("features",[]):
		if feature.name==tag and int(feature.level)==level:
			return "%s · Level %d · %s" % [tag,level,feature.text]
	return "Level %d · %s" % [level,tag]

func calculate(state: Dictionary) -> Dictionary:
	var race = items[state.race]
	var job = items[state["class"]]
	var bg = items[state.background]
	var level := int(state.level)
	var pb := 2 + floori((level - 1) / 4.0)
	var stats := {"Proficiency":pb}
	var mods := {}
	var issues := []
	var sources := {}
	var points = allocations(state)
	var left = point_budget(state)-points.size()
	if left:
		issues.append("Assign %d ability points in Review → Level." % left)
	for i in range(6):
		var key = pack.attributes[i]
		var increase = points.count(key)
		if job.id=="barbarian" and level==20 and key in ["STR","CON"]:
			increase += 4
		var from_feats = effect(state,key)
		stats[key] = int(state.scores[i] + race.bonus[i])+increase+from_feats
		mods[key] = floori((stats[key] - 10) / 2.0)
		sources[key] = "%d base %+d %s" % [state.scores[i],race.bonus[i],race.name]
		if increase:
			sources[key] += " + %d progression" % increase
		if from_feats:
			sources[key] += " + %d feat" % from_feats
		var trained_save = key in job.saves or (job.id=="monk" and level>=14) or (job.id=="rogue" and level>=15 and key=="WIS")
		stats[key + " save"] = mods[key] + (pb if trained_save else 0)
	var active_feats = feats(state)
	for id in active_feats.values():
		var block = feat_block(state,id,stats)
		if block:
			issues.append("Replace %s in Feats. %s." % [items[id].name,block])
	# Records from before class choices existed remain complete until a choice is made.
	if state.has("picks"):
		for group in groups(state):
			var missing = open_picks(state,group)
			if missing>0:
				issues.append("Choose %d more under Traits → Choices → %s." % [missing,group.name])
	var hp_bonus = race.get("hp",0) + effect(state,"hp")
	var per_level = mods.CON + hp_bonus
	var average := int(job.die / 2.0) + 1
	stats.HP = int(job.die + (level - 1) * average + level * per_level)
	sources.HP = "%d + %d × %d, CON %+d and traits %+d per level" % [job.die,level-1,average,mods.CON,hp_bonus]
	stats.Speed = int(race.speed) + effect(state,"speed")
	stats.Initiative = mods.DEX + effect(state,"initiative")
	stats.Capacity = stats.STR * 15 * (1 + effect(state,"capacity"))
	var trained := trained_skills(state)
	var expert := []
	for group in groups(state):
		if group.id=="expertise":
			expert = picks(state,group)
	var fixed = granted(state)
	var eligible = skills_for(state)
	if state.skills.size() != skill_count(state):
		issues.append("Choose %d class skills." % skill_count(state))
	for skill in state.skills:
		if skill not in eligible or skill in fixed:
			issues.append("Replace %s in Skills." % skill)
	for skill in pack.skills:
		stats[skill] = mods[pack.skills[skill]] + (pb if skill in trained else 0) + (pb if skill in expert else 0)
		sources[skill] = pack.skills[skill] + (" + " + bg.name if skill in bg.skills else (" + " + race.name if skill in race.get("skills",[]) else (" + " + job.name if skill in trained else ""))) + (" + Expertise" if skill in expert else "")
	stats.Passive = 10 + stats.Perception + effect(state,"passive")
	var gear = items.get(state.gear)
	var damage := ""
	stats.AC = 10 + mods.DEX
	sources.AC = "Unarmored + DEX"
	if gear == null or gear.owner != job.id:
		issues.append("Choose compatible equipment for " + job.name + ".")
	else:
		var styles := []
		for group in groups(state):
			if group.has("styles"):
				styles.append_array(picks(state,group))
		var defended: bool = "defense" in styles and gear.armor>10
		var heavy: bool = gear.armor >= 16
		stats.AC = int(gear.armor) + (0 if heavy else mods.DEX) + (1 if defended else 0)
		sources.AC = gear.name + ("" if heavy else " + DEX") + (" + Defense" if defended else "")
		if heavy and stats.STR < 13 and race.id != "hill":
			stats.Speed -= 10
		if job.has("defense"):
			stats.AC += mods[job.defense]
			sources.AC += " + " + job.defense
		var natural = effect(state,"base_ac")
		if natural and gear.armor<=10:
			stats.AC = natural + mods.DEX
			sources.AC = active_path(state).name + " + DEX"
		if job.id == "monk" and level >= 2:
			stats.Speed += 10 + 5*int(level>=6) + 5*int(level>=10) + 5*int(level>=14) + 5*int(level>=18)
		var attack_mod: int = maxi(mods.STR,mods.DEX) if gear.ability == "best" else mods[gear.ability]
		stats.Attack = attack_mod + pb + (2 if gear.get("grip")=="ranged" and "archery" in styles else 0)
		stats.Damage = attack_mod + (2 if gear.get("grip")=="one" and "dueling" in styles else 0)
		damage = "%s%+d %s" % [gear.dice,stats.Damage,gear.damage]
		sources.Attack = "%+d ability + %d proficiency" % [attack_mod,pb] + (" + 2 Archery" if stats.Attack != attack_mod + pb else "")
	var features := [job.detail]
	for n in range(2,level+1):
		var unlocked = tags(state,n)
		if unlocked.size():
			features.append("Level %d · " % n + " · ".join(unlocked))
	if casting(state):
		stats["Spell attack"] = mods[job.casting] + pb
		stats["Save DC"] = 8 + stats["Spell attack"]
		var progress = floori(level/2.0) if job.id == "paladin" else level
		stats.Prepared = int(job.known[level-1]) if job.has("known") else maxi(1,progress + mods[job.casting])
		if not unit:
			var valid = options("spell",state).filter(func(e):return e.tier == 0).map(func(e):return e.id)
			for id in state.cantrips:
				if id not in valid:
					issues.append("Replace " + items[id].name + ".")
			var available = book(level,state).map(func(s): return s.id)
			if state.cantrips.size() != cantrip_count(state):
				issues.append("Select %d cantrips." % cantrip_count(state))
			if state.prepared.size() != stats.Prepared:
				issues.append("Choose %d spells." % stats.Prepared)
			for spell in state.prepared:
				if spell not in available:
					issues.append("Replace " + items[spell].name + ".")
	elif job.id == "fighter":
		features.append(items[state.style].name + " · " + items[state.style].detail)
	if unit:
		issues.append_array(unit.issues(state))
	if state.name.strip_edges().is_empty():
		issues.append("Enter a name under Identity.")
	return {"stats":stats,"mods":mods,"issues":issues,"sources":sources,"features":features,"damage":damage}

func delta(proposal: Dictionary) -> String:
	var before = calculate(c)
	var after = calculate(proposal)
	var changes := []
	for key in after.stats:
		var diff = after.stats[key] - before.stats.get(key,after.stats[key])
		if diff != 0:
			changes.append("%s %+d" % [key,diff])
	if before.damage != after.damage:
		changes.append(after.damage if after.damage else "Replace gear")
	for issue in after.issues:
		if issue not in before.issues:
			changes.append(issue)
	return "  ·  ".join(changes)

func compatible(record: Dictionary) -> bool:
	if record.get("version") != pack.version or not record.get("id") is String or not record.id.is_valid_identifier():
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
	if state.has("subclass") and (not state.subclass is String or items.get(state.subclass,{}).get("kind")!="subclass"):
		return false
	if not state.get("feats",{}) is Dictionary or not state.get("picks",{}) is Dictionary:
		return false
	for slot in state.get("feats",{}):
		var id = state.feats[slot]
		if not slot is String or not id is String or items.get(id,{}).get("kind")!="feat":
			return false
	for key in state.get("picks",{}):
		var known = pack.get("choices",[]).filter(func(g):return g.id==key)
		var chosen = state.picks[key]
		if known.is_empty() or not chosen is Array or chosen.size()>32:
			return false
		for id in chosen:
			if not id is String or chosen.count(id)!=1:
				return false
			if not (pack.skills.has(id) if known[0].has("source") else id in known[0].options):
				return false
	for key in ["name","appearance","alignment","personality","ideals","bonds","flaws","story"]:
		if not state.get(key,"") is String or (c.has(key) and not state.has(key)):
			return false
	for key in ["class","race","background","gear","style"]:
		if not items.has(state.get(key)) or items[state[key]].kind != key:
			return false
	for key in ["scores","skills","prepared","cantrips"]:
		if not state.get(key) is Array:
			return false
		for value in state[key]:
			if state[key].count(value) != 1:
				return false
			if key == "skills" and not pack.skills.has(value):
				return false
			if key in ["prepared","cantrips"] and (not items.has(value) or items[value].kind != "spell" or (items[value].tier == 0) != (key == "cantrips")):
				return false
	var scores = state.scores.duplicate()
	for score in scores:
		if typeof(score) not in [TYPE_FLOAT, TYPE_INT] or score != int(score) or int(score) not in [8,10,12,13,14,15]:
			return false
	return scores.size() == 6 and (unit.valid(state) if unit else not state.has("attacks"))
