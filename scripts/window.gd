extends Node
## On a PC, F11 or Alt+Enter switches between a window and the full screen.


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not OS.has_feature("mobile"):
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			var full := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
			get_window().mode = Window.MODE_MAXIMIZED if full else Window.MODE_FULLSCREEN
			get_viewport().set_input_as_handled()
