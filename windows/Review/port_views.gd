extends SceneTree
var g
var output:String
var verify_only:=DisplayServer.get_name()=="headless"
var views=0
func _initialize():call_deferred("run")

func capture(label:String,position:Vector3,direction:Vector3):
	g.ocean.stream_at(Vector2(position.x,position.z))
	g.eye.global_position=position
	g.eye.look_at(position+direction.normalized()*30.,Vector3.UP)
	g.eye.fov=73.
	g.ocean.update_world(4700.,.13,g.vessel.global_position,g.heading,0.,position,true,false,0.,false,0.)
	if not verify_only:
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if not img or img.save_jpg(output.path_join(label+".jpg"),.94)!=OK:
			printerr("Could not capture ",label);quit(1);return
	views+=1

func run():
	var here=get_script().resource_path.get_base_dir()
	var fixed=JSON.parse_string(FileAccess.get_file_as_string(here.path_join("channel-cameras.json")))
	var version=ProjectSettings.get_setting("application/config/version","review")
	output="user://terrain-reviews/"+str(version)
	if not verify_only:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.inspecting=true
	g.set_process(false);g.set_physics_process(false);g.muted=true
	for id in g.atlas.ports.size():
		g.new_game(id,2,0);g.ui.hide()
		g.get_node("Capture").hide()
		g._process(0.)
		var port=g.atlas.ports[id]
		var local_cam=Vector2(160.,83.)
		var approach=g.atlas.at(id,local_cam)
		# Prefer a navigable point along the actual route if the generic offset is on land.
		if g.atlas.height_at(approach)>-.9:
			var lane=g.atlas.route(id,(id+1)%g.atlas.ports.size())
			approach=port.p
			for pt in lane:
				if pt.distance_to(port.p)>90. and g.atlas.height_at(pt)<-.9:
					approach=pt;break
		var inland=g.atlas.at(id,Vector2(-port.city.L-35.,0.))
		var origin=Vector3(approach.x,2.6,approach.y)
		var tag="%02d-%s"%[id+1,port.name.replace(" ","-")]
		await capture(tag+"-approach",origin,Vector3(inland.x,4.4,inland.y)-origin)
		var shore=g.atlas.at(id,Vector2(-port.city.L-6.8,14.))
		var target=g.atlas.at(id,Vector2(-port.city.L-10.,55.))
		origin=Vector3(shore.x,3.13,shore.y)
		await capture(tag+"-quay",origin,Vector3(target.x,2.3,target.y)-origin)
		if id==0:
			for bearing in [0.,30.,60.]:
				var theta=deg_to_rad(bearing)
				await capture("Port-Royal-skyline-%03d"%int(bearing),Vector3(0,2.6,0),Vector3(sin(theta),0,-cos(theta)))
		if id==1:
			for label in ["reach","bend","mouth","opposite"]:
				var pose=fixed[label];var eye_pos=pose.origin;var dir=pose.forward
				await capture("Passage-Fort-"+label,Vector3(eye_pos[0],eye_pos[1],eye_pos[2]),Vector3(dir[0],dir[1],dir[2]))
		await process_frame
	print("Reviewed ",views," views. ",ProjectSettings.globalize_path(output));quit()
