extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var path="user://atlantic-v3.cfg"
	if g.atlas.ports.size()==17:
		g.new_game(5,0,2);g.tied=false;g.clock=18271.;g.p+=Vector2(414.,-521.);g.set_dest(12);g.update_weather(.1)
		var ok:bool=g.write_save()
		print("LEGACY PROFILE ",ok);quit(0 if ok else 1);return
	var hash1:=FileAccess.get_sha256(path)
	var c=ConfigFile.new()
	if c.load(path)!=OK:quit(1);return
	var ok:bool=g.read_save() and g.p==c.get_value("ship","p") and g.clock==18271. and g.econ.hull==2 and g.econ.stocks.size()==49
	g.active=true;g.resume()
	ok=ok and g.write_save() and g.read_save() and FileAccess.get_sha256(path)==hash1 and FileAccess.file_exists("user://americas-v1.cfg")
	print("LEGACY PRESERVED ",ok," ",g.clock," ",g.p," ",g.econ.stocks.size());quit(0 if ok else 1)
