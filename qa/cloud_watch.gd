extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var af=g.ocean.atmosphere
	var fixtures:Array=JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("trip_fixture.json")))
	var fail:=0
	var cells:Array=[]
	for f in fixtures:
		f.world_state.seed=int(f.world_state.seed)
		if not af.voyage.restore(f.world_state):fail+=1
		var pos:=Vector2(f.physical_e_s_m[0],f.physical_e_s_m[1])
		var c:Dictionary=af.voyage.sample(pos,af.voyage.seconds).cell
		if c.get("id","")!=f.storm_id:fail+=1
		print("REPLAY ",f.image," ",c.get("id","")," strength ",c.get("strength",0.)," range ",pos.distance_to(c.get("center",pos)))
		if not c.is_empty():cells.append(c)
	var pos:=Vector2.ZERO
	af.observer_metres=pos
	for hz in [30,60,120]:
		af.reset_cell()
		var last:=0.;var id:="";var mx:=0.
		for i in 70*hz:
			var c:Dictionary={}
			if i>=hz and i<50*hz:
				c=cells[0 if i<20*hz else 1].duplicate()
				c.center=Vector2(14000.,0.);c.strength=.8
			af.follow_cell(c,1./hz)
			mx=maxf(mx,absf(af.visual_weight-last))
			if id!=str(af.visible_cell.get("id","")) and last>.0001:fail+=1
			last=af.visual_weight;id=str(af.visible_cell.get("id",""))
			if i in [18*hz,48*hz] and last<.999:fail+=1
		if last!=0. or mx>.13/hz:fail+=1
		print("TRANSITION ",hz,"-Hz max weight change ",mx)
	quit(int(fail>0))
