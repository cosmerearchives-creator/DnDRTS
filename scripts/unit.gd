extends RefCounted

const Data = preload("res://scripts/data.gd")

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
var learn := ""                # the class a commoner is on the way to learn

# Spells and conditions: the game time at which each ends, or is ready again.
var spell_ready := 0.0
var second_ready := 0.0
var mend_ready := 0.0
var raging := 0.0
var rooted := 0.0
var stunned := 0.0
var slowed := 0.0
var sneaked := -9.0
var mocked := false            # rolls its next attack twice and takes the worse
var inspired := false          # adds 1d6 to its next attack roll

var cargo := 0
var gather := 0.0
var ore_cell := Vector2i(-1, -1)


func setup(new_kind: String, new_level: int) -> void:
	kind = new_kind
	level = new_level
	refresh(true)


func refresh(full_heal: bool) -> void:
	var missing := max_hp - hp
	stats = Data.stats(kind, level)
	max_hp = stats.hp
	hp = max_hp if full_heal else maxi(1, max_hp - missing)


func radius() -> float:
	return 0.45 if kind in ["wagon", "ogre"] else 0.28


func ac() -> int:
	return stats.ac


func title() -> String:
	return "%s  Lv %d" % [kind.capitalize(), level] if level > 0 else kind.capitalize()
