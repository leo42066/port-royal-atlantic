extends SceneTree

var failed := false

func _initialize():
	call_deferred("run")

func click(chart, button: MouseButton, position: Vector2, pressed: bool, shift := false):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.pressed = pressed
	event.shift_pressed = shift
	chart._gui_input(event)

func check(ok: bool, label_text: String):
	print("WAYPOINT ", "PASS " if ok else "FAIL ", label_text)
	failed = failed or not ok

func run():
	var atlas = load("res://atlas.gd").new()
	atlas.setup()
	var chart = load("res://chart.gd").new()
	chart.atlas = atlas
	chart.size = Vector2(940, 480)
	root.add_child(chart)
	chart.zoom = 1.0
	var edge: Vector2 = atlas.world.ORIGIN
	var right: Vector2 = edge + Vector2(atlas.world.WIDTH, 0)
	var center: Vector2 = chart.size * 0.5
	chart.focus_point = right - Vector2(4, 0)
	click(chart, MOUSE_BUTTON_LEFT, center + Vector2(10, 0), true, true)
	click(chart, MOUSE_BUTTON_LEFT, center + Vector2(10, 0), false)
	check(chart.marks.size() == 1, "placed across map edge")
	chart.focus_point = edge + Vector2(6, 0)
	click(chart, MOUSE_BUTTON_LEFT, center, true)
	check(chart.moving_mark == 0, "grabbed same mark from opposite side")
	click(chart, MOUSE_BUTTON_LEFT, center, false)
	# Older careers can contain marks saved in any wrapped copy of the world.
	chart.marks = PackedVector2Array([right + Vector2(atlas.world.WIDTH + 6, 0), edge + Vector2(80, 0)])
	click(chart, MOUSE_BUTTON_RIGHT, center, true)
	check(chart.marks.size() == 1 and chart.marks[0] == edge + Vector2(80, 0), "deleted only the old mark at the cursor")
	chart.free()
	quit(int(failed))
