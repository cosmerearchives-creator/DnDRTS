extends RefCounted

const Data = preload("res://scripts/data.gd")
const Builds = preload("res://scripts/builds.gd")

const SIZES := {"wagon": 0.45, "ogre": 0.45, "troll": 0.42, "giant": 0.6, "dragon": 0.9}  # radius, in cells

var is_building := false
var id := 0
var team := 0
var kind := ""
var level := 0
var xp := 0
var pos := Vector2.ZERO       # in map cells
var facing := Vector2(1, 0)
var hp := 1
var max_hp := 1
var stats := {}
var alive := true

var order := "idle"           # idle, move, amove, attack, train, harvest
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
var raging := 0.0
var rooted := 0.0
var stunned := 0.0
var slowed := 0.0
var sneaked := -9.0
var asleep := 0.0
var hexed := 0.0               # rolls twice and takes the worse
var weak := 0.0                # deals half damage
var feared := 0.0
var turned := 0.0              # fights for the other side until then
var marked := false            # the next attack against it rolls twice and takes the better
var mocked := false            # rolls its next attack twice and takes the worse
var inspired := false          # adds 1d6 to its next attack roll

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
var expires := INF             # raised skeletons fall apart again

var size := 0.28
var flying := false
var burned := -9.0             # when fire or acid last hurt it; trolls stop healing
var regrown := 0.0
var steady := 0.0              # a boss cannot be held again until then
var pace := INF                # raiders march together at the speed of the slowest

var cargo := 0
var gather := 0.0
var ore_cell := Vector2i(-1, -1)


func setup(new_kind: String, new_level: int) -> void:
	kind = new_kind
	level = new_level
	size = SIZES.get(kind, 0.28)
	refresh(true)
	flying = stats.has("flies")


func refresh(full_heal: bool) -> void:
	var missing := max_hp - hp
	stats = Builds.stats(build, level) if not build.is_empty() and level > 0 else Data.stats(kind, level)
	max_hp = stats.hp
	hp = max_hp if full_heal else maxi(1, max_hp - missing)


## How strong one effect from perks.gd is on this unit, 0 without it.
func perk(key: String) -> float:
	return build.perks.get(key, 0.0) if not build.is_empty() else 0.0


func radius() -> float:
	return size


func flies() -> bool:
	return flying


func ac() -> int:
	return stats.ac


## The highest level this unit can ever reach.
func cap() -> int:
	return build.max_level if not build.is_empty() else Data.MAX_LEVEL


func title() -> String:
	if not build.is_empty():
		return "%s  Lv %d" % [build.name, level]
	return "%s  Lv %d" % [kind.capitalize(), level] if level > 0 else kind.capitalize()
