extends SceneTree
var g
var failures := 0
func _initialize():call_deferred("run")
func walk(dir:Vector2):
	g.yaw=Vector2.UP.angle_to(dir)
	g.walk(1./60.)

func crossing(up:bool,offset:float,held:String)->bool:
	var p=g.passage
	g.below=up
	var direction:=Vector2.DOWN if up else Vector2.UP
	var entry:Vector2=(p.lower if up else p.upper)-direction*.12+Vector2(offset,0)
	if up:g.below_at=entry
	else:g.deck=entry
	var entered:=false
	var sidestepped:=false
	for i in 480:
		walk(direction)
		if p.route==p.STAIRS:
			entered=true
			if not sidestepped and p.progress>.4 and p.progress<.6:
				var old:float=p.lane
				walk(Vector2.LEFT if offset>0. else Vector2.RIGHT)
				sidestepped=absf(p.lane-old)>.005
		elif entered:
			return p.route==p.FREE and g.below!=up and sidestepped and g.econ.carry_id==held
	return false

func run():
	g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(12,0,2)
	g.set_process(false);g.set_physics_process(false);g.ashore=false;g.helm=false;g.tied=true
	g.econ.accept(0)
	var box:Dictionary=g.econ.packages.values()[0]
	var key:=InputEventKey.new();key.keycode=KEY_W;key.physical_keycode=KEY_W;key.pressed=true
	Input.parse_input_event(key);Input.flush_buffered_events()
	for hull in [0,2,3,4,5,6]:
		g.econ.hull=hull;g.build_ship()
		var p=g.passage
		p.hatch_open=true
		g._process(1.)
		for loaded in [false,true]:
			g.econ.move_piece(box,"hand" if loaded else "staged")
			var held:String=g.econ.carry_id
			for up in [false,true]:
				for side in [-1.,0.,1.]:
					g.ashore=false;g.helm=false;p.route=p.FREE
					var offset:float=side*minf(.30,p.stair_lane()-.035)
					if not crossing(up,offset,held):
						print("FAIL stairs ",hull," up ",up," loaded ",loaded," offset ",offset)
						failures+=1
		if hull==2:
			var coaming:MeshInstance3D=g.vessel.find_child("HatchCoaming",true,false)
			var mesh:=coaming.mesh.generate_triangle_mesh()
			for x in [-.35,0.,.35]:
				for z in [-.62,-.2,.22,.57,.83]:
					var a:=coaming.to_local(g.vessel.to_global(Vector3(x,1.9,z)))
					var b:=coaming.to_local(g.vessel.to_global(Vector3(x,-.44,z)))
					if not mesh.intersect_segment(a,b).is_empty():
						print("FAIL solid geometry in ketch hatch at ",x," ",z)
						failures+=1
	var release:=key.duplicate() as InputEventKey
	release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
	print("72 cargo stair crossings and 15 ketch opening probes; ",failures," failures")
	g.queue_free();await process_frame;quit(1 if failures else 0)
