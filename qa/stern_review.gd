extends SceneTree
const Yard=preload("res://world/yards.gd")
func _initialize():call_deferred("run")
func run():
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true
	var sun:=DirectionalLight3D.new();root.add_child(sun)
	sun.rotation_degrees=Vector3(-32,16,0)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#879bad")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE;env.ambient_light_energy=.75;cam.environment=env
	for i in 14:
		var v=preload("res://fleet.gd").new()
		root.add_child(v);v.build(i%7,i<7)
		Yard.fit_ensign(v,Yard.CLASSIC[i%7])
		var h:float=[1.39,.90,2.07,2.66,3.74,4.83,3.16][i%7]
		var len:float=v.LENGTH[i%7]
		cam.position=Vector3(.18,h+.1,len*.5+v.BEAM[i%7]*.61)
		cam.fov=59
		for j in 3:await process_frame
		await RenderingServer.frame_post_draw
		var kind:String=["sloop","shallop","ketch","merchantman","fluyt","galleon","escort"][i%7]
		var file:=OS.get_environment("STERN_REVIEW").path_join(("player-" if i<7 else "traffic-")+kind+".jpg")
		if root.get_texture().get_image().save_jpg(file,.94)!=OK:quit(1);return
		v.free()
	quit()
