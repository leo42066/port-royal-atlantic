extends SceneTree
const Detail=preload("res://art/fleet_detail.gd")
const Fleet=preload("res://fleet.gd")
var g
var failures:=0
var count:=0
var hull:=0
var load_case:=0
# Measured waypoints inside the curved framing, never used for player collision.
const LANE=[.72,0.,1.57,1.88,2.03,2.70,1.90]
const BOW=[-2.31,0.,-3.91,-6.19,-7.18,-8.35,-4.48]
const AFT=[2.64,0.,2.52,4.77,7.18,8.34,3.39]
func _initialize():call_deferred("run")

func check(ok:bool,what:String):
	if not ok:
		failures+=1
		print("FAIL ",hull,"/",load_case," ",what)

func inspect_models():
	var records:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/open_hold_models.json"))
	check(records.size()==48,"model count")
	var seen:={}
	for path:String in records:
		var r:Array=records[path]
		var remap:=ConfigFile.new()
		check(remap.load("res://"+path+".import")==OK and remap.get_value("remap","path")=="res://"+r[0],"fresh remap "+path)
		check(FileAccess.get_sha256("res://"+r[0])==r[1] and not seen.has(r[1]),"unique imported hash "+path)
		seen[r[1]]=true
		var scene:PackedScene=load("res://"+path)
		var obj=scene.instantiate()
		var faces:=0
		var uv2:=false
		for node in obj.find_children("*","MeshInstance3D",true,false):
			if not node.mesh:continue
			for i in node.mesh.get_surface_count():
				faces+=node.mesh.surface_get_array_index_len(i)/3
				if node.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV2:uv2=true
		check(faces>0 and (uv2 or not ("canvas" in path or "sails" in path)),"mesh and canvas UV2 "+path)
		print("MODEL ",path," ",faces," ",r[1]," glb ",r[2])
		obj.free()
	print("FLEET loaded ",seen.size()," distinct imported scene hashes")
	for i in 7:
		var v=Fleet.new();root.add_child(v);v.build(i)
		var nodes=v.get_child(1).find_children("*","MeshInstance3D",true,false)
		var ids=nodes.map(func(n):return n.get_instance_id())
		for size in [640.,270.,560.,1100.]:
			var meshes=nodes.map(func(n):return n.mesh)
			check(Detail.inspect(v,size),"switch detail")
			v.animate(.016,.3,1.8,.9,.2)
			check(ids==v.get_child(1).find_children("*","MeshInstance3D",true,false).map(func(n):return n.get_instance_id()) and meshes!=nodes.map(func(n):return n.mesh),"stable nodes and changed meshes "+str(i))
		v.free()

func layout()->Array:
	var columns:=[]
	# x, first z, count, row pitch, number high. Leave a path around the stacks.
	match hull:
		0:columns=[[0.,-2.12,2,.60,3],[0.,1.23,3,.60,2]]
		1:columns=[[.44,-.47,4,.62,1],[-.44,-.47,4,.62,1]]
		2:columns=[[.82,-2.99,4,.59,3],[1.,.38,3,.61,2]]
		3:columns=[[1.24,-5.67,3,.62,3],[1.24,-.64,9,.59,3]]
		4:columns=[[1.41,-6.59,4,.59,3],[1.41,-.8,12,.61,3],[.65,.37,10,.61,2]]
		5:columns=[[2.,-7.70,5,.59,3],[1.20,-7.70,5,.59,3],[2.,-3.83,19,.61,3],[1.2,1.16,11,.61,2]]
		6:columns=[[1.29,-3.64,11,.59,2],[.55,.43,5,.58,2]]
	return columns

func fill():
	g.econ.packages.clear();g.econ.lots.clear();g.econ.carry_id="";g.stow.sync()
	if load_case==0:return
	var lot={"id":922,"good":"Sailmaker’s canvas","lb":57,"qty":0,"barrels":0,"origin":0,"dest":1,"done":0,"private":false,"staged":0,"hand":0,"aboard":0,"fee":67,"rate":4,"bonus":0,"service":true,"deadline":g.clock+1.e6}
	if hull!=1 and load_case==1:lot.barrels=1
	g.econ.lots.append(lot)
	for row in layout():
		for side in ([1] if hull<=1 else [-1,1]):
			for j in row[2]:
				if load_case==1 and j%2==1:continue
				var x:float=side*row[0]
				var z:float=row[1]+j*row[3]
				var top:float=g.stow.deck_top(z,x) if hull==1 else 0.
				for level in (1 if load_case==1 else int(row[4])):
					var piece:Dictionary=g.econ.create_piece(lot,lot.qty,"deck" if hull==1 else "hold")
					lot.qty+=1
					var h:float=g.stow.size_of(piece).y
					piece.at=Vector3(x,top+h*.5+.002,z)
					top+=h+.002
	lot.aboard=lot.qty
	g.stow.sync()

func walk_to(target:Vector2)->bool:
	for n in 500:
		var d:Vector2=target-g.below_at
		if d.length()<.006:return true
		var old:Vector2=g.below_at
		g.apply_walk(d.normalized(),minf(.033,d.length()/1.8))
		if old==g.below_at or g.passage.route!=0 or not g.sole.clear(g.below_at):break
	print("STOP ",g.below_at," going to ",target," route ",g.passage.route)
	return false

func stairs(down:bool)->bool:
	var d:=Vector2.UP if down else Vector2.DOWN
	for i in 360:
		g.apply_walk(d,1./60.)
		if g.passage.route==0 and g.below==down:return true
	return false

func save_test():
	var old:Vector2=g.below_at if hull!=1 else g.deck
	g.stow.snapshot()
	var cargo:Dictionary={}
	for uid in g.stow.bodies:cargo[uid]=g.stow.bodies[uid].transform
	check(g.write_save() and g.read_save(),"career round trip")
	check(g.below==(hull!=1) and old.distance_to(g.below_at if hull!=1 else g.deck)<.001,"saved position "+str(old))
	check(g.stow.bodies.size()==cargo.size(),"piece count")
	for uid in cargo:
		var a:Transform3D=cargo[uid]
		var b:Transform3D=g.stow.bodies[uid].transform
		check(b.origin.distance_to(a.origin)<.002 and b.basis.x.distance_to(a.basis.x)<.002 and b.basis.y.distance_to(a.basis.y)<.002,"cargo pose "+uid)
	g.set_process(false);g.set_physics_process(false);g.helm=false

func hand_test():
	var uid=g.stow.bodies.keys()[0]
	var piece=g.econ.packages[uid]
	var at:Vector3=g.stow.bodies[uid].position-g.stow.HOLD_OFFSET
	g.stow.draw_cargo()
	g.eye.global_position=g.interior.to_global(at+Vector3(.13,.65,.60))
	g.eye.look_at(g.interior.to_global(at),g.interior.global_basis.y)
	var picked:Dictionary=g.stow.pick_target()
	check(picked.get("uid","")==uid,"pick marked cargo")
	if picked.is_empty():return
	g.stow.grab(picked)
	var home:Vector2=g.below_at
	check(walk_to(home+Vector2(.11,0.)) and walk_to(home) and g.econ.carry_id==uid,"carry and walk")
	# Set down using the normal hand-distance projection and physics query.
	var x:float=[-.59,0.,-1.16,-1.49,-1.64,-2.12,-1.53][hull]
	var place:=Vector3(x,.48,[1.75,0.,2.28,3.49,6.79,7.78,2.99][hull])
	g.econ.cargo_turn=0.;piece.pitch=0.;piece.roll=0.
	# Stand on clear floor beside the row and look down into the gap.
	# Looking from aft would put intervening cargo in the pickup ray.
	var across:=.48 if hull==6 else .74
	var stance:=place+Vector3(across,sqrt(g.stow.hand_distance**2-across**2),0.)
	check(g.sole.clear(Vector2(stance.x,stance.z)),"unobstructed barrel handling stance")
	g.eye.global_position=g.interior.to_global(stance)
	g.eye.look_at(g.interior.to_global(place),g.interior.global_basis.y)
	var msg:String=g.stow.put_down(piece)
	check(piece.where=="hold" and g.econ.carry_id=="" and piece.at.distance_to(place)<.002,"hand release "+msg)
	if piece.where!="hold":return
	for n in 45:await physics_frame
	g.stow.snapshot()
	check(absf(piece.at.y-g.stow.size_of(piece).y*.5)<.036,"freight settled")
	g.stow.step(.016);g.stow.draw_cargo()
	g.eye.look_at(g.stow.visuals[uid].global_position,g.interior.global_basis.y)
	var again:Dictionary=g.stow.pick_target()
	check(again.get("uid","")==uid,"retrieve after release, selected "+again.get("uid","nothing"))
	if again.get("uid","")==uid:
		g.stow.grab(again)
		check(g.econ.carry_id==uid and piece.where=="hand","retrieve same barrel into hand")

func exercise():
	g.below=false;g.helm=false;g.tied=false;g.ashore=false;g.speed=2.;g.station=""
	g.passage.route=0;g.passage.hatch_open=false
	fill()
	for n in 30:await physics_frame
	g.stow.step(.016);g.stow.draw_cargo()
	check(g.stow.bodies.size()==g.econ.packages.size(),"rigid bodies")
	if hull==1:
		check(not g.passage.door_rig and g.sole==null and not g.passage.stairs.visible,"deck only")
		for p in g.econ.packages.values():check(p.where=="deck","deck freight")
		g.deck=Vector2(0,2.3)
		g.apply_walk(Vector2(.2,.4),.02)
		save_test()
		return
	g.deck=g.passage.upper+Vector2(0,.13)
	g.passage.toggle_hatch()
	check(g.passage.hatch_open,"open lids")
	g.passage.door_rig.hatch_target=1.42
	g.vessel.animate(1.,.4,1.8,1.,1.)
	check(stairs(true),"descend")
	if not g.below:return
	var cross_z:float=g.passage.lower.y-.045
	var center:=Vector2(0,cross_z)
	check(walk_to(center),"leave stairs")
	var width:float=LANE[hull]
	var extremes:=[]
	for sign_x in [-1.,1.]:
		var x:float=width*sign_x
		var side:=Vector2(x,cross_z)
		check(walk_to(side),"reach side "+str(sign_x))
		var edge:Vector2=g.sole.slide(side,Vector2(sign_x*4.,0))
		check(absf(edge.x)>width-.01 and g.sole.clear(edge) and not g.sole.timber_clear(edge+Vector2(sign_x*.04,0)),"frame stops travel")
		extremes.append(edge.x)
		check(walk_to(edge),"walk against hull")
		save_test()
		check(walk_to(side),"step in")
		var end_x:float=x*.785 if hull==2 else x
		check(walk_to(Vector2(end_x,BOW[hull])) and walk_to(side),"forward")
		check(walk_to(Vector2(x,AFT[hull])),"aft")
		if hull==2:
			check(walk_to(Vector2(0,2.52)) and walk_to(Vector2(0,4.55)) and walk_to(Vector2(0,2.52)) and walk_to(Vector2(x,2.52)),"ketch doorway and berth")
		if hull==0:check(g.interior.find_child("ToolLockerMark",true,false)!=null and g.interior.find_child("Bosuns locker and tools",true,false)!=null and not g.sole.clear(Vector2(0,-2.69)),"sloop tools")
		check(walk_to(side) and walk_to(center),"return along side")
	print("FLEET reached ",hull,"/",load_case," hull x=",extremes," fore and aft z=",[BOW[hull],4.55 if hull==2 else AFT[hull]])
	g.apply_walk(Vector2(.8,.6),.012)
	check(g.below_at.x>.01 and g.below_at.y>center.y,"diagonal underway")
	check(walk_to(center),"align")
	if load_case>0:
		var pos:Vector3=g.stow.bodies.values()[0].position-g.stow.HOLD_OFFSET
		var blocked:=Vector2(pos.x,pos.z)
		var safe:Vector2=g.sole.restore(blocked)
		check(g.stow.occupied_floor(blocked) and g.sole.clear(safe) and blocked.distance_to(safe)<1.6,"recover around cargo")
		if load_case==1:
			var cargo_key:String=g.stow.bodies.keys()[0]
			g.below_at=blocked
			check(g.write_save() and g.read_save(),"obstructed career reload")
			check(g.sole.clear(g.below_at) and g.below_at.distance_to(safe)<.05 and pos.distance_to(g.stow.bodies[cargo_key].position-g.stow.HOLD_OFFSET)<.002,"nearest clear recovery leaves freight untouched")
			g.below_at=center
			await physics_frame
			await hand_test()
	check(stairs(false),"ascend")
	g.passage.toggle_hatch()
	check(not g.passage.hatch_open,"close lids")

func run():
	inspect_models()
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.voyage_music.engaged=true
	g.new_game(0,0,0);g.set_process(false);g.set_physics_process(false);g.muted=true;g.resume()
	for i in 7:
		hull=i
		g.econ.packages.clear();g.econ.lots.clear();g.econ.hull=i;g.build_ship()
		check(g.dock_contact.hull.size()>2 and is_instance_valid(g.ship_lamps),"outline and lighting")
		# Sample between measured stations, not at a common longitudinal
		# coordinate. The sloop and the big ships have disjoint mounting runs.
		var stations:Array=JSON.parse_string(FileAccess.get_file_as_string("res://MarineGear/FleetSlots.json"))[g.angling.Rail.HULL[i]].filter(func(row):return row.side=="starboard")
		stations.sort_custom(func(a,b):return a.z_m<b.z_m)
		var z:=lerpf(stations[0].z_m,stations[1].z_m,.61)
		for side in [-1.,1.]:
			var rail:Dictionary=g.angling.Rail.fit(i,side,z)
			check(not rail.is_empty() and rail.hull==i and signf(rail.at.x)==side,"continuous rail fit")
			if rail.is_empty():continue
			g.angling.bag.mounts.append(rail)
			g.angling.draw(g.clock)
			var holder=g.angling.mounts[g.angling.bag.mounts.size()-1]
			check(holder.find_child("RodSeat",true,false)!=null and g.vessel.to_local(holder.global_position).distance_to(rail.at)<.002,"real rail seat and attachment transform")
		g.angling.bag.mounts.clear()
		g.angling.saved_equipment()
		for mode in 3:
			load_case=mode
			var old:=failures
			await exercise()
			count+=1
			print("FLEET ",Fleet.NAMES[i]," ",["empty","partial","heavy"][mode]," pieces=",g.econ.packages.size()," capacity=",Fleet.SLOTS[i]," errors=",failures-old)
			await process_frame
	print("FLEET FINISHED ",count," failures=",failures)
	g.free();quit(int(failures>0))
