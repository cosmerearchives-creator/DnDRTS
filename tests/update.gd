extends SceneTree
## One start of the game with the updater on. Run by tests/update.py.

const Boot = preload("res://scripts/boot.gd")
var case := ""


func _initialize() -> void:
	case = OS.get_cmdline_user_args()[0]
	create_timer(35.0).timeout.connect(func(): print("FAIL %s timed out" % case); quit(1))
	Boot.active = true
	Boot.source = "http://127.0.0.1:%s/%s/" % [OS.get_cmdline_user_args()[1] if case != "offline" else "9", case]
	Boot.folder = "user://test_updates_" + case
	_play.call_deferred()


func expect(ok: bool, what: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", case, what])


## Starts the game and gives the version that ended up running.
func start() -> String:
	change_scene_to_file("res://boot.tscn")
	await process_frame
	await process_frame
	var boot = current_scene
	if case in ["skip", "shell"]:
		while boot.row.get_child_count() == 0:
			await process_frame
		await create_timer(0.5).timeout
		boot.row.get_child(boot.row.get_child_count() - 1).pressed.emit()
	while current_scene == null or current_scene.get("muster") == null:
		await process_frame
	return load("res://scripts/version.gd").NAME


func _play() -> void:
	var installed := str(ProjectSettings.get_setting("application/config/version"))
	var file := Boot.folder + "/0.99.pck"
	match case:
		"broken":     # the last two starts never got going
			Boot.write_state({"version": "0.99", "tries": 2, "bad": []})
			FileAccess.open(file, FileAccess.WRITE).store_string("x")
		"leftover":   # the data was deleted
			Boot.write_state({"version": "0.98", "tries": 0, "bad": []})
		"installed_newer":
			Boot.write_state({"version": "0.5", "tries": 0, "bad": []})
			FileAccess.open(Boot.folder + "/0.5.pck", FileAccess.WRITE).store_string("x")
	var ran: String = await start()
	var state: Dictionary = Boot.read_state()
	if case in ["good", "leftover", "installed_newer"]:
		expect(ran == "0.99" and state.version == "0.99" and FileAccess.file_exists(file), "the new version runs at once (%s)" % ran)
		expect(state.tries == 1, "and is on trial")
		await create_timer(3.5).timeout
		expect(Boot.read_state().tries == 0, "until the game has run for a moment")
		expect(not FileAccess.file_exists(Boot.folder + "/0.5.pck"), "older data is gone")
	else:
		expect(ran == installed, "the installed version runs (%s)" % ran)
		expect(state.version == "" and not FileAccess.file_exists(file), "nothing is left behind")
		expect(("0.99" in state.bad) == (case in ["junk", "broken"]), "a version that does not start is not tried again")
	for f in DirAccess.get_files_at(Boot.folder):
		DirAccess.remove_absolute(Boot.folder + "/" + f)
	DirAccess.remove_absolute(Boot.folder)
	quit()
