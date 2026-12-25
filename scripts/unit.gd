extends RefCounted

const Data = preload("res://scripts/data.gd")
const Builds = preload("res://scripts/builds.gd")
const Gear = preload("res://scripts/gear.gd")

const SIZES := {"wagon": 0.45, "ogre": 0.45, "troll": 0.42, "giant": 0.6, "dragon": 0.9, "aurochs": 0.5, "bear": 0.42, "griffin": 0.45, "mammoth": 0.7, "fiend": 0.45, "witch": 0.32, "imp": 0.26, "wyvern": 0.45, "colossus": 0.6, "avatar": 0.9, "gobhound": 0.32, "gobbat": 0.36, "scarab": 0.42, "skyeye": 0.26, "falcon": 0.36, "rhino": 0.5, "mechanist": 0.4, "cannon": 0.48, "spider": 0.6, "marauder": 0.7, "serpent": 0.5, "eel": 0.46, "turtle": 0.55, "sub": 0.6}  # radius, in cells

var is_building := false
var id := 0
var team := 0
var kind := ""
var look := ""                 # which pictures it is drawn with
var level := 0
var xp := 0
var mark := 1                  # how good a machine is by now, 1 to 3; see MARKS in data.gd
var earned := 0.0              # and what it has learned
var pos := Vector2.ZERO       # in map cells
var facing := Vector2(1, 0)
var hp := 1
var max_hp := 1
var stats := {}
var alive := true
var unseen := 0          # which sides cannot see it, one bit for each; see sight.gd
var hidden: bool:        # you cannot see it; for what is yours: the warchief cannot
	get:
		return hidden_from(Data.ENEMY if team == Data.PLAYER else Data.PLAYER)
	set(v):
		hide_from(Data.ENEMY if team == Data.PLAYER else Data.PLAYER, v)

var order := "idle"           # idle, move, amove, attack, force, train, harvest
var dest := Vector2.ZERO
var target = null             # enemy unit or building
var goal_building = null      # training building we are walking to
var inside = null             # training building we are in
var home := Vector2.ZERO      # monsters return here; ignored when raiding
var guard := false

var path := PackedVector2Array()
var path_i := 0
var repath := 0.0
var stuck := 0.0
var cooldown := 0.0
var rounds := 0                # how many attacks it has begun
var exposed := -1.0           # everyone sees it until then; see LONG in data.gd
var struck := -9.0            # when the last attack began
var think := 0.0
var second_wind := 0.0
var train_progress := 0.0
var build := {}                # what the Character Creator made of them, if anything
var learn := ""                # the class a commoner is on the way to learn

# Spells and conditions: the game time at which each ends, or is ready again.
var spell_ready := 0.0
var second_ready := 0.0
var mend_ready := 0.0
var tech_ready := 0.0
var blink_ready := 0.0
var raging := 0.0
var rooted := 0.0
var stunned := 0.0
var slowed := 0.0
var sneaked := -9.0
var asleep := 0.0
var hexed := 0.0               # deals a quarter less
var weak := 0.0                # deals half damage
var feared := 0.0
var turned := 0.0              # fights for another side until then
var loyal := 0                 # and this is its own
var marked := false            # the next blow against it does more
var mocked := false            # its next blow does half
var inspired := false          # its next blow does more

# What specialties do; see perks.gd.
var burn_left := 0.0           # fire damage still to come
var burn_tick := 0.0
var burn_by = null
var ward := 0.0                # an ally's protection, until warded
var warded := 0.0
var might := 0.0
var mighty := 0.0
var trick_ready := 0.0
var raise_ready := 0.0
var undying_ready := 0.0
var splashed := -9.0
# What an ability lends it; see POWERS in data.gd.
var rallied := 0.0
var fury := 0                  # how many of its own it saw fall just now
var furious := 0.0             # until then
var frenzied := 0.0            # faster until then
var saved := 0.0               # cannot die until then
var winged := 0.0
var wings_from := 0.0
var expires := INF             # raised skeletons fall apart again

var size := 0.28
var flying := false
var swims := false              # lives in the water and never leaves it
var burned := -9.0             # when fire or acid last hurt it; trolls stop healing
var regrown := 0.0
var climbs := false            # rocks and trees are no obstacle
var salvo := 0                 # rockets it has fired of this round
# Only for a rocket, which is a unit that nobody commands.
var rocket := false
var by = null                  # who fired it
var from := Vector2.ZERO
var blind := false             # fired at a spot on purpose: hurts friends as well
var claimed := 0               # how many already shoot at it
var siege := 0.0               # until then it keeps at the wall that is in its way
var grip := 1.0                # how much of its time a hold still lasts; halves when repeated
var gripped := 0.0             # until then a new hold counts as a repeat
var pace := INF                # raiders march together at the speed of the slowest

var cargo := 0
var gather := 0.0
var ore_cell := Vector2i(-1, -1)


func hidden_from(side: int) -> bool:
	return unseen & (1 << side) != 0


func hide_from(side: int, yes: bool) -> void:
	unseen = unseen | (1 << side) if yes else unseen & ~(1 << side)


func setup(new_kind: String, new_level: int) -> void:
	kind = new_kind
	level = new_level
	size = SIZES.get(kind, 0.28)
	refresh(true)
	flying = stats.has("flies")
	climbs = stats.has("climbs")
	swims = stats.has("swims")
	rocket = kind == "skylance"


## What helps it see at night: "night" for eyes that need no light, "sonar", "lantern", or nothing. See sight.gd.
func sense() -> String:
	return build.get("sense", "") if build.get("sense", "") != "" else stats.get("sense", "")


func refresh(full_heal: bool) -> void:
	var missing := max_hp - hp
	stats = Builds.stats(build, level) if not build.is_empty() and level > 0 else Data.stats(kind, level)
	if stats.has("marks"):
		stats.hp = roundi(stats.hp * (1.0 + Data.MARKS.hp * (mark - 1)))
		if mark == 3:
			stats["regrows"] = stats.hp * Data.MARKS.mends * Data.ROUND
	max_hp = stats.hp
	look = build.get("look", kind) if level > 0 else kind + str(mark) if stats.has("marks") else kind
	hp = max_hp if full_heal else maxi(1, max_hp - missing)


## How strong one effect from perks.gd is on this unit, 0 without it.
func perk(key: String) -> float:
	return build.perks.get(key, 0.0) if not build.is_empty() else stats.get("perks", {}).get(key, 0.0)


func radius() -> float:
	return size


## Fetches gold instead of fighting.
func gathers() -> bool:
	return Data.GATHERERS.has(kind)


func flies() -> bool:
	return flying


## The share of this kind of damage it shrugs off. A foe who hones in gets past some of it.
func resist(type: String, hone: float = 0.0) -> float:
	return stats.guard[0 if Gear.physical(type) else 1] * (1.0 - minf(hone, 1.0)) if type != "" else 0.0


## The share by which everything that holds, slows or weakens it is shortened.
func tenacity() -> float:
	return stats.guard[2]


## How much more damage it does for its Mark.
func force() -> float:
	return 1.0 + Data.MARKS.power * (mark - 1)


## What it has to have earned for the next Mark, 0 when there is none.
func next_mark() -> float:
	return stats.xp * Data.MARKS.after[mark - 1] if stats.has("marks") and mark < 3 else 0.0


## How far along its way a rocket is, 0 to 1.
func flown() -> float:
	return clampf(from.distance_to(pos) / maxf(0.1, from.distance_to(dest)), 0.0, 1.0)


## The highest level this unit can ever reach.
func cap() -> int:
	return build.max_level if not build.is_empty() else Data.MAX_LEVEL


func title() -> String:
	if not build.is_empty():
		return "%s  Lv %d" % [build.name, level]
	if Data.BEASTS.has(kind):
		return Data.BEASTS[kind].get("one", Data.BEASTS[kind].name) + ("  " + Data.MARKS.names[mark - 1] if stats.has("marks") else "")
	if rocket:
		return "Skylance"
	return "%s  Lv %d" % [kind.capitalize(), level] if level > 0 else kind.capitalize()
