extends SceneTree
var failed := 0
func _initialize():call_deferred("run")
func check(ok:bool,message:String):
	if not ok:
		print("FAIL ",message)
		failed+=1

func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.new_game(12,0,2);g.set_process(false);g.set_physics_process(false)
	g.helm=false;g.ashore=false;g.roll=true;g.passage.hatch_open=true
	g.deck=Vector2(-.15,4.5);g.yaw=.75;g.pitch=-.24
	var holder:Node3D=g.mount_lamps.mounted[0]
	var wick:OmniLight3D=holder.lights[0]
	var camera_offset:=Vector3.ZERO
	var max_error:=0.
	var highest:float=-INF
	var lowest:float=INF
	g.econ.gear.lamps[0].lit=true
	for frame in 120:
		g.clock=30000+frame*.06;g._process(.06)
		var observed:Vector3=g.eye.to_local(wick.global_position)
		if frame==0:camera_offset=observed
		max_error=maxf(max_error,camera_offset.distance_to(observed))
		highest=maxf(highest,g.vessel.rotation.z);lowest=minf(lowest,g.vessel.rotation.z)
	check(max_error<.015 and highest-lowest>.001,"Rigid bracket moves relative to fixed deck camera")
	print("Ketch relative wick error in metres ",max_error," over roll range ",highest-lowest," radians")
	check(holder.get("intensity_scale")==4.0 and is_equal_approx(wick.light_energy,2.64),"Player lantern uses the selected 4x output on load")
	var last_energy:float=0.
	for factor in [1.,2.,3.,4.]:
		holder.set("intensity_scale",factor)
		g.mount_lamps.update(g.clock)
		if factor==1.:last_energy=wick.light_energy
		check(is_equal_approx(wick.light_energy,last_energy*factor),"Incorrect mounted-ship intensity ratio")
	var docks:=0
	for i in g.atlas.ports.size():
		var h=load("res://harbor.gd").new();root.add_child(h)
		h.id=i;h.plan=g.atlas.ports[i].city;h.add_child(h.loads);h.add_child(h.lamps);h.place_lamps()
		check(is_equal_approx(h.lamps.intensity_scale,4.0),"Dock lamps use the selected 4x output")
		check(h.lamps.berths.size()==1+h.plan.piers.size(),"Missing pair at "+g.atlas.ports[i].name)
		for j in h.lamps.berths.size():
			var p:Dictionary=h.lamps.berths[j]
			var midpoint:float=0. if j==0 else h.plan.piers[j-1][2]
			check(p.lights.size()==2 and p.lights[0].position.z<midpoint and p.lights[1].position.z>midpoint,"Wrong side at berth")
			for lamp:OmniLight3D in p.lights:
				check(h.on_pier(Vector2(lamp.position.x,lamp.position.z)),"Wick beyond deck edge")
			docks+=1
		h.lamps.illumination(-1.,0.)
		for lamp in h.lamps.lights:check(lamp.visible and lamp.light_energy>0.,"Missing night light")
		h.lamps.illumination(.4,0.)
		for lamp in h.lamps.lights:check(not lamp.visible and lamp.light_energy==0.,"Daytime dock light")
		h.free()
	print("Checked ",docks," dock pairs at ",g.atlas.ports.size()," ports; ",failed," failures")
	g.queue_free();await process_frame;quit(1 if failed else 0)
