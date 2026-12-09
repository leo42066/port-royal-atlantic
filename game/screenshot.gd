extends CanvasLayer

var capture_button := Button.new()
var folder_button := Button.new()
var tools_row := HBoxContainer.new()
var notification := Label.new()
var timer := Timer.new()
var in_flight := false
var queued := 0
var folder := ""
var sequence := 0
var menu:Control

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var canvas := Control.new()
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(tools_row)
	tools_row.theme=preload('res://ui/maritime.gd').build()
	tools_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tools_row.offset_left = -323
	tools_row.offset_right = -20
	tools_row.offset_top = -48
	tools_row.offset_bottom=-13
	tools_row.add_theme_constant_override("separation",8)
	capture_button.text = "Screenshot  [F12]"
	folder_button.text = "Open screenshots"
	for button in [capture_button,folder_button]:
		tools_row.add_child(button)
		button.focus_mode = Control.FOCUS_NONE
	capture_button.pressed.connect(request_capture)
	folder_button.pressed.connect(open_folder)
	canvas.add_child(notification)
	notification.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notification.offset_left = -560
	notification.offset_right = 560
	notification.offset_top = -164
	notification.offset_bottom = -124
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notification.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notification.add_theme_constant_override("outline_size",6)
	notification.add_theme_color_override("font_outline_color",Color("#172327"))
	notification.hide()
	add_child(timer)
	timer.one_shot = true
	timer.timeout.connect(notification.hide)
	call_deferred("locate_menu")

func locate_menu() -> void:
	menu = get_parent().ui.menu

func _process(_delta:float) -> void:
	tools_row.visible = is_instance_valid(menu) and menu.visible and not in_flight

func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F12 or event.keycode == KEY_F12):
		get_viewport().set_input_as_handled()
		request_capture()

func folders() -> PackedStringArray:
	var result := PackedStringArray()
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not pictures.is_empty():
		result.append(pictures.path_join("Port Royal Atlantic"))
	result.append(ProjectSettings.globalize_path("user://screenshots"))
	return result

func announce(message:String) -> void:
	notification.text = message
	notification.show()
	timer.start(4.)

func request_capture() -> void:
	queued += 1
	if in_flight:
		return
	in_flight = true
	while queued > 0:
		queued -= 1
		timer.stop()
		notification.hide()
		tools_row.hide()
		await RenderingServer.frame_post_draw
		var game=get_parent()
		if game.active:
			var captured:=false
			for candidate in folders():
				var result:=ForgeVoyageCapture.save_frame(game.ocean.atmosphere,game.eye,candidate,
					{"chart_origin_xyz":[game.chart_origin.x,0.,game.chart_origin.z],"destination":game.atlas.ports[game.dest].name,"heading_deg":fposmod(rad_to_deg(game.heading),360.),"speed_kn":game.speed*1.943844})
				if result.has("png"):
					folder=candidate
					announce("Screenshot saved   •   "+result.png)
					captured=true
					break
			if not captured:announce("Could not save the voyage screenshot and weather record.")
			continue
		var shot := get_viewport().get_texture().get_image()
		if shot == null or shot.is_empty():
			announce("Could not read the game window.")
			continue
		var stamp := Time.get_datetime_string_from_system().replace(":","-").replace("T","_")
		var saved := false
		for candidate in folders():
			if DirAccess.make_dir_recursive_absolute(candidate) != OK:
				continue
			var path := ""
			while true:
				sequence += 1
				path = candidate.path_join("Port-Royal_%s_%04d.png" % [stamp,sequence])
				if not FileAccess.file_exists(path):
					break
			if shot.save_png(path) == OK:
				folder = candidate
				announce("Screenshot saved   •   " + path)
				saved = true
				break
		if not saved:
			announce("Screenshot could not be saved. Check the free space and folder permissions.")
	in_flight = false

func open_folder() -> void:
	var candidates := PackedStringArray([folder]) if not folder.is_empty() else folders()
	for candidate in candidates:
		if DirAccess.make_dir_recursive_absolute(candidate) == OK and OS.shell_open(candidate) == OK:
			return
	announce("Could not open the screenshots folder.")
