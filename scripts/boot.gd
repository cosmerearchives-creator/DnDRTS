extends Control
## The first thing that runs. Looks for a newer version on GitHub, downloads its game data and starts it.
## Must not preload any other part of the game: whatever is loaded before the new data stays old.

# Raise this together with "shell" in tools/release.sh when an update needs a new APK and EXE:
# another Godot version, new permissions, or changes to this file or project.godot.
const SHELL := 1
const TRIES := 2             # starts that may fail before an update is given up

# Tests change these.
static var source := "https://github.com/cosmerearchives-creator/DnDRTS/releases/"
static var folder := "user://updates"
static var game := "res://main.tscn"
static var active := not OS.has_feature("editor")

var installed := str(ProjectSettings.get_setting("application/config/version", "0"))
var state := {}              # "version" of the downloaded data, "tries" since it last worked, "bad" versions
var web := HTTPRequest.new()
var words := Label.new()
var bar := ProgressBar.new()
var row := HBoxContainer.new()
var fetching := 0            # size of the download that is running
var skipped := false
signal answered(install: bool)


func _ready() -> void:
	_draw_page()
	if active:
		state = read_state()
		_check_last()
		await _look()
		_apply()
	_start.call_deferred()


func _draw_page() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color("090a10")
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	middle.add_child(col)
	words.add_theme_font_size_override("font_size", 24)
	words.add_theme_color_override("font_color", Color("f5d393"))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.custom_minimum_size.x = 560
	words.text = "DnDRTS"
	col.add_child(words)
	bar.custom_minimum_size.y = 28
	bar.visible = false
	col.add_child(bar)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	add_child(web)
	web.use_threads = true
	web.download_chunk_size = 262144


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 64)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action)
	row.add_child(b)


func _process(_delta: float) -> void:
	if fetching > 0:
		bar.value = 100.0 * web.get_downloaded_bytes() / fetching


# --- what is on this device ----------------------------------------------

static func read_state() -> Dictionary:
	var out := {"version": "", "tries": 0, "bad": []}
	var parser := JSON.new()
	if FileAccess.file_exists(folder + "/state.json") and parser.parse(FileAccess.get_file_as_string(folder + "/state.json")) == OK and parser.data is Dictionary:
		out.version = str(parser.data.get("version", ""))
		var tries = parser.data.get("tries")
		out.tries = int(tries) if tries is float else 0
		if parser.data.get("bad") is Array:
			out.bad = parser.data.bad
	return out


static func write_state(what: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder + "/state.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(what))


static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var m := int(x[i]) if i < x.size() else 0
		var n := int(y[i]) if i < y.size() else 0
		if m != n:
			return m > n
	return false


func _pack(version: String) -> String:
	return "%s/%s.pck" % [folder, version]


func _forget(bad: bool) -> void:
	if bad and not state.version in state.bad:
		state.bad.append(state.version)
	DirAccess.remove_absolute(_pack(state.version))
	state.version = ""
	state.tries = 0
	write_state(state)


## Drops data that is older than the installed game, missing, or did not start.
func _check_last() -> void:
	if state.version == "":
		return
	if not state.version.is_valid_filename() or not newer(state.version, installed) or not FileAccess.file_exists(_pack(state.version)):
		_forget(false)
	elif state.tries >= TRIES:
		_forget(true)


func _current() -> String:
	return state.version if state.version != "" else installed


# --- what is on GitHub ---------------------------------------------------

func _look() -> void:
	words.text = "Looking for updates..."
	web.timeout = 6.0
	if web.request(source + "latest/download/update.json") != OK:
		return
	var reply: Array = await web.request_completed
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		return  # no connection: play what is here
	var parser := JSON.new()
	if parser.parse(reply[3].get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return
	var news: Dictionary = parser.data
	var version := str(news.get("version", ""))
	if not version.is_valid_filename() or not newer(version, _current()) or version in state.bad:
		return
	var part = news.get("data")
	if int(news.get("shell", 0)) > SHELL:
		await _offer_install(version)
	elif part is Dictionary and str(part.get("url", "")).begins_with(source) and str(part.get("sha256", "")).length() == 64:
		await _download(version, part)


func _offer_install(version: String) -> void:
	words.text = "Version %s has to be installed again.\nYour units and factions are kept." % version
	_button("Get it", func(): answered.emit(true))
	_button("Play this one", func(): answered.emit(false))
	if await answered:
		OS.shell_open(source + "latest")


func _download(version: String, part: Dictionary) -> void:
	var temp := folder + "/download.tmp"
	DirAccess.make_dir_recursive_absolute(folder)
	words.text = "Updating to version %s (%d MB)" % [version, ceili(float(part.get("size", 0)) / 1048576.0)]
	bar.visible = true
	_button("Skip for now", func():
		skipped = true
		web.cancel_request()
		web.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray()))
	web.timeout = 0.0
	web.download_file = temp
	fetching = maxi(1, int(part.get("size", 0)))
	# A connection that has gone quiet should not keep anyone from playing.
	var watch := Timer.new()
	watch.wait_time = 20.0
	var seen := [-1]
	watch.timeout.connect(func():
		if web.get_downloaded_bytes() == seen[0]:
			web.cancel_request()
			web.request_completed.emit(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())
		seen[0] = web.get_downloaded_bytes())
	add_child(watch)
	watch.start()
	var good := false
	if web.request(part.url) == OK:
		var reply: Array = await web.request_completed
		good = not skipped and reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200
	fetching = 0
	watch.queue_free()
	web.download_file = ""
	if good and FileAccess.get_sha256(temp) == part.sha256 and DirAccess.rename_absolute(temp, _pack(version)) == OK:
		if state.version != "":
			DirAccess.remove_absolute(_pack(state.version))
		state.version = version
		state.tries = 0
		write_state(state)
	else:
		DirAccess.remove_absolute(temp)


# --- starting ------------------------------------------------------------

func _apply() -> void:
	if state.version == "":
		return
	state.tries += 1
	write_state(state)
	if not ProjectSettings.load_resource_pack(_pack(state.version)):
		_forget(true)


func _start() -> void:
	var tree := get_tree()
	if active and state.version != "":
		tree.create_timer(3.0).timeout.connect(settle.bind(tree))
	tree.change_scene_to_file(game)


## The game is running, so the update works.
static func settle(tree: SceneTree) -> void:
	var main = tree.current_scene
	if main != null and main.get("hud") != null and main.hud.is_inside_tree():
		var now := read_state()
		now.tries = 0
		write_state(now)
