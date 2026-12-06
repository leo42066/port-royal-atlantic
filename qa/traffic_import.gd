extends SceneTree
func _initialize():call_deferred("run")
func account(g)->Dictionary:
	var counts:Array=g.econ.stocks.duplicate(true)
	var inbound:Dictionary=g.econ.inbound.duplicate()
	for s in g.traffic.ships:
		if s.n<=0:continue
		counts[s.a][s.g]+=s.n
		var k:=str(s.b)+"/"+str(s.g)
		inbound[k]=int(inbound.get(k,0))-int(s.n)
	for k in inbound.keys():
		if inbound[k]==0:inbound.erase(k)
	return {"stock":counts,"inbound":inbound,"p":g.p,"clock":g.clock,"hull":g.econ.hull,"money":g.econ.money,"loads":g.econ.packages.duplicate(true),"board":g.econ.board.duplicate(true)}
func run():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.set_process(false);g.set_physics_process(false)
	var old:=OS.get_environment("STAGE")=="old"
	var file:="user://traffic_fixture.dat"
	if old:
		g.new_game(0,-1,2);g.econ.money=1335;g.econ.accept(0)
		g.traffic.update(.12,g.p,1.,g.ocean,.1)
		var one:Dictionary=g.traffic.ships[0]
		var snapshot:=account(g)
		var f:=FileAccess.open(file,FileAccess.WRITE);f.store_var([snapshot,one]);f.close()
		print("IMPORT original ",g.traffic.ships.size()," ships, ",g.econ.packages.size()," player packages")
		quit(int(g.traffic.ships.size()!=295 or not g.write_save() or g.econ.packages.is_empty()));return
	if not g.read_save():quit(2);return
	var data:Array=FileAccess.open(file,FileAccess.READ).get_var()
	var expected:Dictionary=data[0]
	var one:Dictionary=data[1]
	var current:=account(g)
	var ok:=true
	# Match the text career serializer's float precision on both sides.
	for k in expected:
		if str_to_var(var_to_str(current[k]))!=str_to_var(var_to_str(expected[k])):
			print("IMPORT differ ",k);ok=false
	var kept:=false
	for s in g.traffic.ships:
		if s.a==one.a and s.b==one.b and s.type==one.type and s.at.distance_to(one.at)<.2 and s.phase==one.phase:kept=true
	ok=ok and kept and g.traffic.ships.size()<=4
	print("IMPORT conserved player packages, board, money, clock, hull, position, all port stocks and reservations ",ok,", ",g.traffic.ships.size()," local, nearest preserved ",kept)
	quit(int(not ok))
