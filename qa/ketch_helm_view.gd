extends SceneTree
# Render the player's ketch with an isolated profile. OUT optionally keeps the two helm views.
const SAIL_MASK := 1 << 18
const TACKS := [-1.0, 1.0]
var game
var failures := 0

func _initialize():
	call_deferred("run")

func frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func rig(side: float, sheet: float, hoist: float, heel_degrees: float):
	game.trim=sheet
	game.sail=hoist
	game.heel=deg_to_rad(heel_degrees)*side
	# Apparent wind for the reported 12 kn wind from 264, 6.2 kn ship heading 189.
	var angle := atan2(12.0*sin(deg_to_rad(75.0)), 6.2+12.0*cos(deg_to_rad(75.0)))
	game.from=game.heading+side*deg_to_rad(75.0)
	game.wind_speed=12.0/1.94384
	game.apparent=side*angle
	game._process(0.0)
	game.vessel.animate(5.0,sheet,game.apparent,hoist,game.clock)

func watch_band(image: Image) -> int:
	# Measure against the world horizon even when the hull and camera are heeled.
	var blocked := 0
	for bearing in range(-45,46):
		for elevation in range(-2,13):
			var azimuth:float=game.heading+deg_to_rad(bearing)
			var altitude:=deg_to_rad(elevation)
			var ray:=Vector3(sin(azimuth)*cos(altitude),sin(altitude),-cos(azimuth)*cos(altitude))
			var screen:Vector2=game.eye.unproject_position(game.eye.global_position+ray*80.)
			var uv:=screen/root.get_visible_rect().size
			if uv.x<0 or uv.y<0 or uv.x>=1 or uv.y>=1:
				push_error("Test viewport does not cover the watch sector")
				return -1
			if image.get_pixelv(Vector2i(uv*Vector2(image.get_size()))).r>.5:
				blocked+=1
	return blocked

func run():
	game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.new_game(12,0,2)
	game.set_process(false)
	game.set_physics_process(false)
	game.muted=true
	game.set_dest(0)
	game.tied=false
	game.helm=true
	game.deck=game.helm_position()
	game.p=game.atlas.route(12,0)[1]
	game.heading=deg_to_rad(189.0)
	game.yaw=0.0
	game.pitch=0.0
	game.speed=6.2/1.94384
	game.seed_weather=1691
	game.weather.configure(1691)
	game.clock=86400.0+3600.0*3.5
	game.update_weather(0.0)
	game.ui.notice_time=0.0
	game.econ.gear.lamps[0].lit=true
	game.mount_lamps.update(game.clock)
	var out:=OS.get_environment("OUT")
	for side:float in TACKS:
		rig(side,.27,1.0,4.0)
		game.hud()
		if out!="":
			await frame()
			var full:=await frame()
			full.save_png(out+"/helm-%s.png"%("port" if side<0 else "starboard"))
	# Retain the production vertex animation. Only the fragment color and
	# visibility layers change for this measurement.
	var ketch=game.vessel.ketch
	for yard:Node3D in ketch.yards:
		for child in yard.get_children():
			if child.name in ketch.SAIL_NAMES:child.layers=SAIL_MASK
	var source:Shader=ketch.CLOTH
	var mask:=Shader.new()
	mask.code=source.code.get_slice("void fragment()",0).replace("render_mode cull_disabled;","render_mode cull_disabled, unshaded, fog_disabled;")+"void fragment(){ ALBEDO=vec3(1.0); }"
	for material:ShaderMaterial in ketch.fabric:
		var params:={}
		for key in ["cut","cloth","hoist","pressure","luff","clock"]:
			params[key]=material.get_shader_parameter(key)
		material.shader=mask
		for key in params:material.set_shader_parameter(key,params[key])
	var black:=Environment.new()
	black.background_mode=Environment.BG_COLOR
	black.background_color=Color.BLACK
	game.eye.environment=black
	game.ui.root.hide()
	var total:=0
	for settings in [[.27,1.,4.], [.10,1.,8.], [.72,1.,8.], [.98,1.,12.], [.42,.48,4.], [.27,.12,0.]]:
		for side:float in TACKS:
			rig(side,settings[0],settings[1],settings[2])
			game.eye.cull_mask=SAIL_MASK
			await frame()
			var img:=await frame()
			var hits:=watch_band(img)
			# A black frame alone is insufficient evidence. Full canvas must be
			# visible somewhere above the sampled navigation sector.
			var bright:=0
			for y in range(0,img.get_height(),4):
				for x in range(0,img.get_width(),4):
					if img.get_pixel(x,y).r>.5:bright+=1
			if hits!=0 or (settings[1]==1.0 and bright<35):failures+=1
			total+=1
			print("sheet ",settings[0]," sail ",settings[1]," heel ",settings[2]," tack ",side," blocked ",hits,"/1365, visible sail samples ",bright)
	print("KETCH HELM: ",total," views, ",failures," failures")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
