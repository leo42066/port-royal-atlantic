extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(2,0,2)
	g.set_process(false);g.set_physics_process(false)
	var tested:=0;var failures:=0
	for k in g.Fleet.KINDS.size():
		g.econ.hull=k;g.build_ship();g.snap_berth();g._process(.016)
		var rig=g.vessel.cargo_rig
		var windlasses:int=g.vessel.find_children("*indlass*","Node3D",true,false).size()
		if not rig:
			print("ANCHOR ",g.Fleet.NAMES[k]," windlass meshes=",windlasses," animated ground tackle absent")
			continue
		rig.ground_tackle(15.,false,g.atlas)
		var stowed:Vector3=rig.anchor.position
		var rope=rig.leads[20] if k==2 else rig.ropes.back()
		var short:float=rope.scale.y
		rig.ground_tackle(15.,true,g.atlas)
		var drop:float=stowed.distance_to(rig.anchor.position)
		var length:float=rope.scale.y
		rig.ground_tackle(15.,false,g.atlas)
		var returned:bool=rig.anchor.position.distance_to(stowed)<.04
		print("ANCHOR ",g.Fleet.NAMES[k]," windlass meshes=",windlasses," drop=",drop," cable scale=",short," to ",length," retrieved=",returned)
		tested+=1
		if drop<.25 or not returned or length<=short:failures+=1
	print("TACKLE animated=",tested," failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
