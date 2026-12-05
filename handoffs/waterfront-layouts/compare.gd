extends "res://review.gd"
var cameras=JSON.parse_string(FileAccess.get_file_as_string("res://cameras.json"))
var plate:=TextureRect.new()
var tray:=CanvasLayer.new()
var button:=Button.new()
func _ready():
	tray.layer=1
	ui.layer=2
	add_child(tray)
	tray.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plate.hide()
	super()
	cam.environment=env
	other.environment=env
func build_ui():
	super()
	var h=city.get_parent()
	var lane=Button.new()
	lane.text="Lane"
	lane.focus_mode=Control.FOCUS_NONE
	lane.pressed.connect(view.bind("lane"))
	h.add_child(lane)
	h.move_child(lane,2)
	button.focus_mode=Control.FOCUS_NONE
	button.pressed.connect(toggle_plate)
	h.add_child(button)
func view(which):
	plate.hide()
	plate.texture=null
	var on_lane=mode=="lane" and which=="walk"
	var start=cam.transform
	super(which)
	if which=="lane":
		var row=cameras[str(id)].Lane
		cam.position=vec(row)
		cam.look_at(vec(row.slice(3)))
		cam.fov=rad_to_deg(2*atan(tan(deg_to_rad(row[6])*.5)*.5625))
	if on_lane:
		cam.transform=start
		body.position=cam.position-Vector3.UP*1.5
		yaw=cam.rotation.y
		pitch=cam.rotation.x
func toggle_plate():
	if not mode in ["harbor","lane"]:return
	if not plate.visible:
		plate.texture=load("res://plates/%d-%s.jpg"%[id,"Landing" if mode=="harbor" else "Lane"])
	plate.visible=not plate.visible
func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_4:view("lane");return
		if e.keycode==KEY_C:toggle_plate();return
	super(e)
func _process(dt):
	super(dt)
	if not district:return
	button.disabled=not mode in ["harbor","lane"]
	button.text="Show live view" if plate.visible else "Show reference"
	heading.text=("ARTIST REFERENCE" if plate.visible else "LIVE LAYOUT PREVIEW")+"   ·   "+district.info.title
	if plate.visible:
		for l in labels.values():l.hide()
	if mode in ["harbor","lane"]:
		detail.text="1 Landing    4 Lane    C Compare    2 Walk    3 Fly    PgUp / PgDn City    M Services    F1 Hide UI    F12 Photo"
