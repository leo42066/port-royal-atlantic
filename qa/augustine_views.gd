extends SceneTree
func _initialize():call_deferred("run")
var g
func shot(key:String):
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("CAPTURE")+"/"+key+".jpg",.91)
func run():
	var a=load("res://atlas.gd").new()
	a.setup()
	a.world=null;a.terrain_source.earth_texture=null;a.terrain_source.world_texture=null;a.terrain_source.earth.clear()
	var h=load("res://harbor.gd").new()
	root.add_child(h);h.atlas=a
	h.build(a.ports[10],10,null)
	var origin=Vector3(-10240,0,-28288)
	h.position-=origin
	h.waterfront.sky(.137)
	var camera:=Camera3D.new();root.add_child(camera);camera.fov=73;camera.current=true
	var sun=DirectionalLight3D.new();root.add_child(sun);sun.look_at(Vector3(.839,-.137,-.527))
	sun.shadow_enabled=false;sun.directional_shadow_max_distance=38.
	var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#91bad0")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#fff4ed");env.ambient_light_energy=.8
	camera.environment=env
	camera.global_position=Vector3(-10406.5791,3.15,-28120.7637)-origin
	camera.global_rotation=Vector3(deg_to_rad(2.05568),-deg_to_rad(237.41487),0)
	await shot("trunk")
	for role in ["office","receiving"]:
		var r=h.plan.waterfront[role]
		var xz:Vector2=r.front
		camera.global_position=h.to_global(Vector3(xz.x+10.,3.7,xz.y))
		camera.look_at(h.to_global(Vector3(xz.x,4.1,xz.y)))
		await shot(role)
		if role!="office":continue
		var pt:Vector2=h.waterfront.at(r,r.spec.markers.Ledger)
		camera.global_position=h.to_global(Vector3(pt.x+1.85,r.floor+1.69,pt.y-2.1))
		camera.look_at(h.to_global(Vector3(pt.x,r.floor+1.1,pt.y)))
		await shot("clerk")
		var entry:Vector2=h.waterfront.at(r,r.spec.markers.StreetEntry)
		var heights=[]
		for i in 33:heights.append(snappedf(h.floor_at(entry+Vector2(float(i)*.2-1.,0)),.01))
		print("threshold ",heights)
		camera.global_position=h.to_global(Vector3(entry.x-2.,r.floor+1.69,entry.y))
		camera.look_at(h.to_global(Vector3(entry.x,2.5,entry.y)))
		await shot("exit")
	var e=load("res://freight_book.gd").new();e.initialize(a);e.hull=2;e.money=800
	var ui=load("res://interface.gd").new()
	var desk=load("res://freight_desk.gd").new();root.add_child(desk);desk.setup(ui)
	if desk.has_method("quote"):desk.quote(10,e,"refit",2)
	desk.display("yard",10,e,a)
	await shot("yard")
	ui.free()
	quit()
