extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var scene:=Node3D.new()
	root.add_child(scene)
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.65,.76,.88)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.85
	world.environment=env
	scene.add_child(world)
	var sun:=DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation=Vector3(-.7,-.5,0.)
	var cam:=Camera3D.new()
	scene.add_child(cam)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(250.,250.)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(.18,.42,.49)
	plane.material=mat
	var water:=MeshInstance3D.new()
	water.mesh=plane
	scene.add_child(water)
	for i in 7:
		var ship=load("res://fleet.gd").new()
		scene.add_child(ship)
		ship.build(i,false)
		var l:float=ship.LENGTH[i]
		for side in [0,1]:
			cam.position=Vector3(.18*l,.14*l,.83*l) if side==0 else Vector3(.57*l,.06*l,.07*l)
			cam.look_at(Vector3(0.,.105*l,.36*l if side==0 else 0.))
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("WATCH_DIR").path_join("hull%d-%d.png"%[i,side]))
		ship.free()
	quit()
