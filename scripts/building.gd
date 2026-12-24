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
var hidden := false      # the other side cannot see it; see sight.gd
var noticed := false     # the other side has seen it at least once
var recalled := false    # hidden by the night, but the other side remembers where it stands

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
