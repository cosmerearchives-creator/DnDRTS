extends Node2D
## Input, camera and the glue between the simulation, the view and the sidebar.

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Ground = preload("res://scripts/ground.gd")
const Builds = preload("res://scripts/builds.gd")
const Hud = preload("res://scripts/hud.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Factions = preload("res://scripts/factions.gd")
const Muster = preload("res://scripts/muster.gd")
const Realms = preload("res://scripts/realms.gd")
const Pointers = preload("res://scripts/pointers.gd")
const Art = preload("res://scripts/art.gd")

const STEP := 1.0 / 30.0

var sim
var view
var hud
var hud_layer := CanvasLayer.new()
var workshop               # the Character Creator, while it is open
var muster                 # the screen before the match, until it starts
var library := {}          # every saved unit; sim.builds has the ones this match offers
var faction := {}          # what this match is played with, empty for none
var ground
var camera := Camera2D.new()

var selected: Array = []
var groups := {}
var pupils: Array = []    # commoners waiting for you to pick their class
var placing := false
var attack_mode := false
var pointer := ""          # what the mouse cursor says a click would do
var aiming := ""           # the ability or superpower that waits for a spot
var drag_from := Vector2.ZERO
var dragging := false
var pressed := false
var panning := false
var paused := false
var backlog := 0.0
var touch := false        # the last input came from a finger
var touches := {}         # finger index -> position, only fingers that began on the map
var touch_from := Vector2.ZERO
var touch_moved := false
var navigating := false   # two fingers were down; ignore the last one until it lifts
var last_tap := Vector2.ZERO
var last_tap_time := -10.0
var mouse := Vector2.ZERO  # last pointer position, in viewport pixels


func _ready() -> void:
	touch = OS.has_feature("mobile")
	Input.set_custom_mouse_cursor(null)
	if touch:
		camera.zoom = Vector2(1.25, 1.25)
	library = Builds.load_all()
	_make_world(0)
	add_child(camera)
	camera.make_current()
	add_child(hud_layer)
	hud = Hud.new()
	hud.main = self
	hud_layer.add_child(hud)
	look_at_cell(Vector2(sim.HOME) + Vector2(4, 0))
	hud.visible = false
	muster = Muster.new()
	muster.main = self
	hud_layer.add_child(muster)


## The map and everything on it, for so many rivals.
func _make_world(rivals: int, water: bool = false) -> void:
	if view != null:
		for old in [ground, view]:
			remove_child(old)
			old.queue_free()
	sim = Sim.new(randi(), "sunken" if water else "ring" if rivals > 0 else "three_lands")
	sim.new_game(rivals)
	sim.builds = library.duplicate()
	ground = Ground.new()
	ground.setup(sim)
	add_child(ground)
	move_child(ground, 0)
	view = View.new()
	view.main = self
	add_child(view)
	move_child(view, 1)


## Starts the match with a realm, with a faction of your own, or with everything when it is empty.
## how: how well the warchief and the rivals play, a row of LEVELS in rival.gd. rivals: how many there are, up to two.
func begin(with: Dictionary = {}, how: String = "normal", rivals: int = 0, water: bool = false) -> void:
	faction = with
	if rivals > 0 or water:
		_make_world(rivals, water)
		hud.map.forget()
		look_at_cell(Vector2(sim.HOME) + Vector2(4, 0))
	if faction.has("realm"):
		var realm: Dictionary = Realms.ALL[faction.realm]
		sim.join(realm, Realms.people(realm))
	else:
		sim.builds = Factions.roster(faction, library)
	# Nobody plays the same realm as you.
	var others := Realms.ALL.keys().filter(func(id): return id != faction.get("realm", ""))
	others.shuffle()
	var colours: Array = [3, 2, 1].filter(func(c): return c != faction.get("colour", 0))
	for i in rivals:
		sim.others[i].play(sim, others[i], how)
		View.TEAM[2 + i] = Factions.COLOURS[colours[i]]
	# The warchief takes one that nobody else has, if there is one.
	sim.rival.play(sim, others[rivals % others.size()], how)
	_warm(range(sim.sides).map(func(side): return sim.realms[side]))
	View.TEAM[Data.PLAYER] = Factions.COLOURS[faction.get("colour", 0)]
	muster.queue_free()
	muster = null
	paused = false
	hud.visible = true
	hud.refresh_builds()
	if not faction.is_empty():
		sim.say("%s takes the field" % faction.name)
	for i in rivals:
		sim.say("Against you: %s" % sim.title(2 + i))


## Only the pictures of those who play stay in memory.
func _warm(playing: Array) -> void:
	Art.keep(Realms.sheets(Realms.ALL.keys().filter(func(id): return Realms.ALL[id] in playing)))


func look_at_cell(cell: Vector2) -> void:
	# Offset so the point is centred in the area left of the sidebar.
	camera.position = View.to_screen(cell) + Vector2(hud.wide * 0.5, 0) / camera.zoom


func mouse_world() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * mouse


func mouse_cell() -> Vector2:
	return View.to_cell(mouse_world())


func placing_cell() -> Vector2i:
	var size: int = Data.BUILDINGS[sim.build.kind].size
	return Vector2i((mouse_cell() - Vector2.ONE * (size - 1) * 0.5).floor())


func army() -> Array:
	return selected.filter(func(s): return not s.is_building and s.team == Data.PLAYER)


func _process(delta: float) -> void:
	if muster != null:
		return
	if not paused:
		backlog = minf(backlog + delta, 0.2)
		while backlog >= STEP:
			backlog -= STEP
			sim.tick(STEP)
	selected = selected.filter(func(s): return s.alive and (s.is_building or s.inside == null) and view.sees(s))
	if not pupils.is_empty() and not (selected.size() == 1 and selected[0].is_building):
		pupils = []
	if aiming != "" and not sim.power_ready(aiming):
		aiming = ""
	if placing and (sim.build.is_empty() or not sim.build.ready):
		placing = false
	_scroll(delta)
	_point()
	view.queue_redraw()


## What a click here would tell your troops to do: move, amove, attack, force, or nothing.
## held: the key that is down, "shift", "ctrl", "alt" or none. The cursor and the click both go by this.
func command(held: String, hit) -> String:
	if placing or aiming != "" or army().is_empty():
		return ""
	match held:
		"shift":
			return "move"
		"ctrl":
			return "force"
		"alt":
			return "amove"
	if hit != null and hit.team != Data.PLAYER:
		return "attack"
	return "amove" if attack_mode else "move" if hit == null else ""


## Shift never attacks, so it wins when several are down.
static func held_key(shift: bool, ctrl: bool, alt: bool) -> String:
	return "shift" if shift else "ctrl" if ctrl else "alt" if alt else ""


## Red attacks, green moves, yellow moves and attacks on the way.
func _point() -> void:
	var now := ""
	if not touch and workshop == null and not dragging and not panning and sim.result == "" and not hud.covers(mouse):
		var held := held_key(Input.is_key_pressed(KEY_SHIFT), Input.is_key_pressed(KEY_CTRL), Input.is_key_pressed(KEY_ALT))
		now = command(held, view.pick(mouse_world()) if held == "" else null)
		if now == "force":
			now = "attack"
	if now != pointer:
		pointer = now
		Input.set_custom_mouse_cursor(Pointers.picture(now), Input.CURSOR_ARROW, Vector2.ONE * Pointers.SIZE * 0.5 if now != "" else Vector2.ZERO)


func _scroll(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if get_window().has_focus() and not dragging and not touch:
		var m := get_viewport().get_mouse_position()
		var area := get_viewport_rect().size
		if Rect2(Vector2.ZERO, area).has_point(m):
			if m.x < 6: dir.x -= 1
			if m.x > area.x - 6: dir.x += 1
			if m.y < 6: dir.y -= 1
			if m.y > area.y - 6: dir.y += 1
	camera.position += dir.limit_length(1.0) * 900.0 * delta / camera.zoom.x
	var half: float = sim.SIZE * View.HALF.x
	camera.position = camera.position.clamp(Vector2(-half, 0), Vector2(half + hud.wide, sim.SIZE * View.HALF.y * 2))


func _input(event: InputEvent) -> void:
	if muster != null:
		return
	if event is InputEventScreenTouch:
		_touch(event)
	elif event is InputEventScreenDrag:
		_touch_drag(event)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		mouse = event.position
		touch = false


func _touch(event: InputEventScreenTouch) -> void:
	touch = true
	if event.pressed:
		if hud.covers(event.position):
			return
		touches[event.index] = event.position
		if touches.size() == 1:
			touch_from = event.position
			touch_moved = false
			navigating = false
			if aiming != "":
				mouse = event.position
		else:
			navigating = true  # a second finger means move/zoom, not tap or box
			dragging = false
		return
	if not touches.has(event.index):
		return
	touches.erase(event.index)
	if event.canceled:
		dragging = false
	elif aiming != "":
		mouse = event.position
		if not navigating:
			_cast(mouse_cell())
	elif dragging:
		dragging = false
		mouse = event.position
		_box_select(Rect2(drag_from, event.position - drag_from).abs(), false)
	elif not touch_moved and not navigating:
		var now := Time.get_ticks_msec() / 1000.0
		var twice := now - last_tap_time < 0.35 and event.position.distance_to(last_tap) < 40.0
		last_tap_time = -10.0 if twice else now
		last_tap = event.position
		mouse = event.position
		if not placing:  # while placing, a tap just moves the building outline
			_click(twice, "")


func _touch_drag(event: InputEventScreenDrag) -> void:
	if not touches.has(event.index):
		return
	var before: Vector2 = touches[event.index]
	if touches.size() == 1:
		if navigating:
			touches[event.index] = event.position
			return
		if not touch_moved and event.position.distance_to(touch_from) < 14.0:
			return
		touch_moved = true
		touches[event.index] = event.position
		if aiming != "":
			mouse = event.position
		elif placing:
			mouse = (mouse + event.position - before).clamp(Vector2.ZERO, get_viewport_rect().size - Vector2(hud.wide, 0))
		else:
			drag_from = touch_from
			mouse = event.position
			dragging = true
	elif touches.size() == 2:
		var other := Vector2.ZERO
		for i in touches:
			if i != event.index:
				other = touches[i]
		touches[event.index] = event.position
		var old_mid := (before + other) * 0.5
		var new_mid := (event.position + other) * 0.5
		var center := get_viewport_rect().size * 0.5
		var anchor := camera.position + (old_mid - center) / camera.zoom
		_zoom(event.position.distance_to(other) / maxf(before.distance_to(other), 1.0))
		# Keep the ground between the fingers under the fingers.
		camera.position = anchor - (new_mid - center) / camera.zoom


## Android back button: back out of whatever is active, then pause.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if workshop != null:
			return  # the creator handles it
		if muster != null:
			if not muster.back():
				get_tree().quit()
			return
		if placing or attack_mode or aiming != "":
			stop_placing()
			attack_mode = false
			aiming = ""
		elif not selected.is_empty():
			clear_selection()
		else:
			paused = not paused
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		paused = true
		touches.clear()
		dragging = false


## Picks an ability or superpower; the next tap says where. Picking it again puts it back.
func aim(id: String) -> void:
	if not sim.power_ready(id):
		var lacks: Array = sim.missing(id)
		sim.say("%s needs: %s" % [Data.POWERS[id].name, ", ".join(lacks)] if not lacks.is_empty() else "%s is not ready yet" % Data.POWERS[id].name)
		return
	stop_placing()
	attack_mode = false
	aiming = "" if aiming == id else id
	mouse = hud.field_center()


func _cast(at: Vector2) -> void:
	var why: String = sim.use_power(aiming, at)
	if why != "":
		sim.say(why)  # and try again
		return
	view.ping(at)
	aiming = ""


func begin_place() -> void:
	placing = true
	aiming = ""
	attack_mode = false
	if touch:
		mouse = hud.field_center()


func confirm_place() -> void:
	if sim.place_build(placing_cell()):
		placing = not sim.build.is_empty()  # walls go on until you stop
	else:
		sim.say("Cannot build there: needs clear ground that you can see, near your base")


func stop_placing() -> void:
	if placing and sim.build.get("ready", false) and Data.BUILDINGS[sim.build.kind].has("wall"):
		sim.cancel_build()
	placing = false


func clear_selection() -> void:
	selected = []
	attack_mode = false


## Sends the waiting commoners to learn a class, or else the nearest free one.
func learn(school, kind: String) -> void:
	var group := pupils.filter(func(u): return u.alive and u.inside == null and u.kind == "commoner")
	pupils = []
	if group.is_empty():
		var free: Array = sim.units.filter(func(u): return u.team == Data.PLAYER and u.kind == "commoner" and u.inside == null and u.order != "train")
		free.sort_custom(func(a, b): return a.pos.distance_to(school.pos) < b.pos.distance_to(school.pos))
		group = free.slice(0, 1)
	if group.is_empty():
		sim.say("No free commoners: recruit some first")
		return
	var sent: int = sim.order_train(group, school, kind)
	sim.say("%d will train as %s" % [sent, sim.builds[kind].name if sim.builds.has(kind) else Data.CLASSES[kind].name])


## Lets the player pick a ZIP saved by the Character Creator.
func open_workshop() -> void:
	if workshop == null:
		touches.clear()
		dragging = false
		workshop = Workshop.new()
		workshop.open(self)


func pick_build() -> void:
	var was_paused := paused  # Android pauses the game while its picker is open
	var dialog := FileDialog.new()
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.zip ; ZIP"])
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	add_child(dialog)
	dialog.file_selected.connect(func(path):
		paused = was_paused
		import_build(path)
		dialog.queue_free())
	dialog.canceled.connect(func():
		paused = was_paused
		dialog.queue_free())
	dialog.popup_centered_ratio(0.9)


func import_build(path: String) -> void:
	var r := Builds.add(path)
	if r.error != "":
		sim.say(r.error)
		return
	library[r.build.id] = r.build
	if muster != null:
		sim.builds = library.duplicate()
		hud.refresh_builds()
		muster.refresh()
		return
	if not faction.is_empty() and not r.build.id in faction.units:
		sim.say("%s is saved. Add it to a faction before the next match." % r.build.name)
		return
	sim.builds[r.build.id] = r.build
	hud.refresh_builds()
	hud.show_page("intelligent")
	sim.say("%s added: %s to level %d" % [r.build.name, Data.CLASSES[r.build.kind].name, r.build.max_level])
	if not r.build.unknown.is_empty():
		sim.say("Attacks this version does not know: " + ", ".join(r.build.unknown).left(60))


func remove_build(id: String) -> void:
	Builds.remove(id)
	Factions.forget(id)
	library.erase(id)
	if muster != null:
		muster.all = Factions.load_all()
		muster.refresh()
	if not sim.builds.has(id):
		return
	sim.say("%s removed from the list" % sim.builds[id].name)
	while id in sim.recruits:
		sim.cancel_recruit(id)
	sim.builds.erase(id)
	hud.refresh_builds.call_deferred()


func select_army() -> void:
	selected = sim.units.filter(func(u): return u.team == Data.PLAYER and u.inside == null and (u.level > 0 or (Data.BEASTS.has(u.kind) and not u.gathers())))
	if selected.is_empty():
		sim.say("No trained troops yet")


func _unhandled_input(event: InputEvent) -> void:
	if muster != null or event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # fingers are handled in _input
	if event is InputEventMouseMotion:
		if panning:
			camera.position -= event.relative / camera.zoom
		elif pressed and event.position.distance_to(drag_from) > 8.0:
			dragging = true
	elif event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event)


func _mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom(1.1)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom(1.0 / 1.1)
		MOUSE_BUTTON_MIDDLE:
			panning = event.pressed
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if placing or attack_mode or aiming != "":
					stop_placing()
					attack_mode = false
					aiming = ""
				else:
					selected = []
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed = true
				drag_from = event.position
				dragging = false
			elif pressed:
				pressed = false
				if aiming != "":
					dragging = false
					_cast(mouse_cell())
				elif dragging:
					dragging = false
					if not placing:
						_box_select(Rect2(drag_from, event.position - drag_from).abs(), event.shift_pressed)
				else:
					_click(event.double_click, held_key(event.shift_pressed, event.ctrl_pressed, event.alt_pressed))


func _zoom(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clamp(Vector2(0.5, 0.5), Vector2(2.5, 2.5))


func _click(twice: bool, held: String) -> void:
	if placing:
		confirm_place()
		return
	var hit = view.pick(mouse_world())
	var troops := army()
	var what := command(held, hit)
	var aimed := attack_mode
	attack_mode = false
	if what == "force":
		if hit != null and hit.team != Data.PLAYER:
			_attack(troops, hit)
		else:
			sim.order_force(troops, hit, mouse_cell())
			view.ping(mouse_cell())
		return
	if what == "attack":
		_attack(troops, hit)
		return
	if what == "amove" or (what == "move" and held == "shift") or (aimed and what == ""):
		sim.order_move(troops, mouse_cell(), what != "move")
		view.ping(mouse_cell())
		return
	if hit != null and hit.team == Data.PLAYER:
		if hit.is_building and hit.def.has("teaches") and not troops.is_empty():
			var novices := troops.filter(func(u): return u.kind == "commoner")
			var sent: int = sim.order_train(troops.filter(func(u): return u.kind != "commoner"), hit)
			if sent > 0:
				sim.say("%d heading to the %s" % [sent, hit.def.name])
			if not novices.is_empty():
				selected = [hit]
				pupils = novices
			if sent > 0 or not novices.is_empty():
				return
		if not hit.is_building and twice:
			select_type(hit)
		elif held == "shift":
			if hit in selected:
				selected.erase(hit)
			else:
				selected = troops + [hit]
		else:
			selected = [hit]
		return
	if hit != null:
		selected = [hit]
		return
	if not troops.is_empty():
		var cell := Vector2i(mouse_cell().floor())
		if sim.ore.has(cell) and sim.sight.knows(cell) and troops.all(func(u): return u.gathers()):
			sim.order_harvest(troops)
		else:
			sim.order_move(troops, mouse_cell())
		view.ping(mouse_cell())
	else:
		selected = []


func _attack(troops: Array, foe) -> void:
	sim.order_attack(troops, foe)
	if not troops.any(func(u): return sim.can_hit(u, foe)):
		sim.say("It flies too high. Archers, casters, towers and flyers can reach it")


func _to_view(world: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world


func _box_select(box: Rect2, add: bool) -> void:
	var found: Array = []
	for u in sim.units:
		if u.team == Data.PLAYER and not u.rocket and u.inside == null and box.has_point(_to_view(View.to_screen(u.pos) - Vector2(0, 10))):
			found.append(u)
	# Leave wagons and the like out of an army selection.
	var troops := found.filter(func(u): return not u.gathers())
	if not troops.is_empty():
		found = troops
	if found.is_empty() and touch:
		return  # an empty swipe should not lose your army
	if add:
		for u in army():
			if not u in found:
				found.append(u)
	selected = found


## All units of the same kind on screen.
func select_type(like) -> void:
	var screen := Rect2(Vector2.ZERO, get_viewport_rect().size - Vector2(hud.wide, 0))
	selected = sim.units.filter(func(u): return u.team == Data.PLAYER and u.inside == null and u.kind == like.kind and u.build == like.build \
		and screen.has_point(_to_view(View.to_screen(u.pos))))


## Nobody is in two groups: joining one means leaving the other.
func set_group(key: int, who: Array) -> void:
	for k in groups:
		groups[k] = groups[k].filter(func(u): return u.alive and not u in who)
	groups[key] = who


func recall_group(key: int) -> void:
	if groups.has(key):
		groups[key] = groups[key].filter(func(u): return u.alive)
		selected = groups[key].filter(func(u): return u.inside == null)


func _key(event: InputEventKey) -> void:
	var key := event.keycode
	if key >= KEY_1 and key <= KEY_9:
		if event.ctrl_pressed:
			set_group(key, army())
		else:
			recall_group(key)
		return
	match key:
		KEY_A:
			attack_mode = not army().is_empty()
		KEY_S:
			sim.order_stop(army())
		KEY_T:
			if not army().is_empty():
				select_type(army()[0])
		KEY_H:
			for b in sim.buildings:
				if b.team == Data.PLAYER:
					look_at_cell(b.pos)
					break
		KEY_P:
			paused = not paused
		KEY_ESCAPE:
			stop_placing()
			attack_mode = false
			aiming = ""
			selected = []
		KEY_F5:
			if sim.result != "":
				get_tree().reload_current_scene()
