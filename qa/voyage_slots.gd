extends SceneTree
var failed:=0
func check(condition:bool,what:String):
	if not condition:failed+=1
	print("VOYAGE ", "PASS " if condition else "FAIL ",what)
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(10,-1,2)
	g.set_physics_process(false);g.set_process(false)
	var old_folder:String=g.profiles.current
	for dest in [0,1,2]:
		var row=g.econ.board[0];row.service=true;row.dest=dest;row.qty=2;row.bonus=0;row.barrels=1
		g.econ.accept(0)
	var expected:={}
	for box in g.econ.packages.values():
		g.econ.move_piece(box,"hold")
		box.at=Vector3(0,1.,-2.+expected.size())
		var dest:int=g.econ.job(box.lot).dest
		expected[box.uid]=g.econ.freight_label(box)
		check(g.atlas.ports[dest].name in expected[box.uid],"package %s retains %s"%[box.uid,g.atlas.ports[dest].name])
	g.stow.sync()
	g.econ.money=192
	check(g.write_save("manual"),"manual save with three contracts")
	var manual:String=g.profiles.files(old_folder,"manual-")[0]
	for balance in [193,194,195,196]:
		g.econ.money=balance
		check(g.write_save("auto"),"record autosave")
	check(g.profiles.files(old_folder,"auto-").size()==3,"only three autosaves retained")
	g.new_game(0)
	check(g.profiles.current!=old_folder,"independent second career")
	check(g.read_save(manual) and g.econ.money==192 and g.stow.bodies.size()==6,"original manual snapshot survives autosaves and another career")
	for id in expected:check(g.econ.freight_label(g.econ.packages[id])==expected[id],"restored route on "+str(id))
	g.active=true
	g.menu_cmd("load_list")
	var pick=g.ui.options.get_node("SavedVoyages")
	check(pick.item_count>=6,"load screen includes both careers and snapshots")
	g.resume()
	g.econ.money=197
	g.write_save()
	g.econ.money=0
	check(g.read_save() and g.econ.money==197,"Continue follows last active career")
	var t=g.traffic
	for kind in 7:
		var boat:Node3D=t.pool[kind][0]
		var lamps=boat.get_node("SternLight")
		lamps.illumination(-.12,600.)
		check(lamps.lights.size()==2 and lamps.lights[0].light_energy>0. and lamps.lights[1].light_energy>0. and lamps.has_node("DistantWick") and lamps.has_node("BowWick"),"lit bow and stern on "+g.Fleet.NAMES[kind])
	var named:={}
	for port in g.atlas.ports:
		for role in ["yard","shop","receiving","office"]:
			var title:String=preload("res://world/waterfront.gd").business(port.name,role)
			if title==port.name or named.has(title):failed+=1;print("VOYAGE FAIL brand ",port.name,role)
			named[title]=true
	check(named.size()==g.atlas.ports.size()*4,"%d distinct businesses"%named.size())
	g.free()
	await process_frame
	quit(int(failed>0))
