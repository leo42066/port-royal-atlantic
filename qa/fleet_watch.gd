extends SceneTree
const MASK=1<<18
var g
func _initialize():call_deferred("run")
func run():
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(12,0,2)
	g.set_process(false);g.set_physics_process(false)
	g.muted=true
	g.tied=false
	g.ui.root.hide()
	var black:=Environment.new()
	black.background_mode=Environment.BG_COLOR
	black.background_color=Color.BLACK
	g.eye.environment=black
	var fails:=0
	for hull in 7:
		g.econ.hull=hull
		g.build_ship()
		g.deck=g.helm_position()
		g.helm=true;g.yaw=0.;g.pitch=0.
		var panels:=0
		var masks:={}
		for part:MeshInstance3D in g.vessel.find_children("*","MeshInstance3D",true,false):
			if part.mesh==null:continue
			for i in part.mesh.get_surface_count():
				var mat=part.get_active_material(i)
				if not mat is ShaderMaterial or not mat.shader or "canvas.gdshader" not in mat.shader.resource_path:continue
				var src:Shader=mat.shader
				if not masks.has(src):
					var mask:=Shader.new()
					mask.code=src.code.get_slice("void fragment()",0).replace("render_mode cull_disabled;","render_mode cull_disabled,unshaded,fog_disabled;")+"void fragment(){ ALBEDO=vec3(1.); }"
					masks[src]=mask
				var values:={}
				for param in src.get_shader_uniform_list():
					var key:String=param.name
					if param.type!=TYPE_OBJECT:
						values[key]=mat.get_shader_parameter(key)
				mat.shader=masks[src]
				for key in values:mat.set_shader_parameter(key,values[key])
				part.layers=MASK;panels+=1
		for tack in [-1.,1.]:
			for night in [false,true]:
				g.clock=38000. if not night else 86000.
				g.heel=deg_to_rad(5.)*tack
				g.apparent=1.07*tack
				g.sail=1.;g.trim=.27
				g._process(0.)
				g.vessel.animate(8.,g.trim,g.apparent,1.,g.clock)
				g.eye.cull_mask=MASK
				await process_frame;await RenderingServer.frame_post_draw
				await process_frame;await RenderingServer.frame_post_draw
				var image:=root.get_texture().get_image()
				var blocked:=0
				var sampled:=0
				for bearing in range(-45,46):
					for el in range(-1,4):
						var az:float=g.heading+deg_to_rad(bearing)
						var elevation:=deg_to_rad(el)
						var ray:=Vector3(sin(az)*cos(elevation),sin(elevation),-cos(az)*cos(elevation))
						var px:Vector2=g.eye.unproject_position(g.eye.global_position+ray*80.)/root.get_visible_rect().size*Vector2(image.get_size())
						if px.x<0 or px.y<0 or px.x>=image.get_width() or px.y>=image.get_height():continue
						sampled+=1
						if image.get_pixelv(Vector2i(px)).r>.6:blocked+=1
				print("WATCH ",hull," ",tack," ",night," sail surfaces ",panels," blocked ",blocked,"/",sampled)
				if panels==0 or sampled==0 or blocked>sampled*.12:fails+=1
	print("FLEET WATCH FINISHED ",fails)
	g.queue_free();await process_frame;quit(1 if fails else 0)
