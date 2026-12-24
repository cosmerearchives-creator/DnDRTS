extends RefCounted

const Data = preload("res://scripts/data.gd")

var is_building := true
var id := 0
var team := 0
var kind := ""
var look := ""           # which picture it is drawn with
var def := {}
var cell := Vector2i.ZERO
var size := 1
var pos := Vector2.ZERO  # centre, in map cells
var hp := 1
var max_hp := 1
var alive := true
var unseen := 0          # which sides cannot see it, one bit for each; see sight.gd
var hidden: bool:        # you cannot see it; for what is yours: the warchief cannot
	get:
		return hidden_from(Data.ENEMY if team == Data.PLAYER else Data.PLAYER)
	set(v):
		hide_from(Data.ENEMY if team == Data.PLAYER else Data.PLAYER, v)
var noticed := false     # you have seen it at least once
var exposed := -1.0       # everyone sees it until then; see LONG in data.gd
var recalled := false    # hidden by the night, but you remember where it stands

var tier := 1
var upgrading := 0.0     # seconds left of an upgrade, or of what a forge is making
var upgrade_time := Data.UPGRADE_TIME
var making := ""
var target_level := 3
var trainees: Array = []
var cooldown := 0.0
var spawn_timer := 0.0


func setup(new_kind: String, at: Vector2i) -> void:
	kind = new_kind
	look = kind
	def = Data.BUILDINGS[kind]
	cell = at
	size = def.size
	pos = Vector2(at) + Vector2.ONE * size * 0.5
	max_hp = def.hp
	hp = max_hp


func hidden_from(side: int) -> bool:
	return unseen & (1 << side) != 0


func hide_from(side: int, yes: bool) -> void:
	unseen = unseen | (1 << side) if yes else unseen & ~(1 << side)


func radius() -> float:
	return size * 0.5


func cap() -> int:
	return Data.TIER_CAP[tier]


## Distance from a point to the edge of the footprint.
func distance_to(p: Vector2) -> float:
	var q := p.clamp(Vector2(cell), Vector2(cell) + Vector2.ONE * size)
	return p.distance_to(q)


func title() -> String:
	return "%s  (Tier %d)" % [def.name, tier] if def.has("teaches") else str(def.name)
