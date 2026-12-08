extends SceneTree
# Run once with the old executable and once with the new one in an isolated QA profile.
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	var target:=OS.get_environment("PRA_MIGRATION_FIXTURE")
	if target.is_empty():quit(2);return
	if OS.get_environment("PRA_WRITE_FIXTURE")=="1":
		g.new_game(0,0,2)
		var e=g.econ;e.money=713.5;e.gear.salt=3;e.gear.bait=85;e.gear.candles=28;e.gear.charcoal=7
		var entry:Dictionary=e.board[0];entry.qty=3;entry.service=true;entry.barrels=2;entry.fee=84;e.accept(0)
		var id:String=e.pantry.add("Lake trout",752,40.)
		e.pantry.bag[id].merge({"origin_zone":"Great Lakes","catch_lat":44.,"catch_lon":-84.})
		e.pantry.locker[id]=e.pantry.bag[id];e.pantry.bag.erase(id)
		var ok:bool=g.write_save("manual") and DirAccess.copy_absolute(ProjectSettings.globalize_path(g.profiles.current+"/resume.cfg"),target)==OK
		print("OLD FIXTURE ",ok);g.free();quit(int(not ok));return
	var old:=ConfigFile.new()
	if old.load(target)!=OK:quit(2);return
	var prior:Dictionary=old.get_value("world","trade")
	var digest:=FileAccess.get_sha256(target)
	var loaded:bool=g.read_save(target)
	var e=g.econ
	var valid:bool=loaded and e.money==prior.money+3 and e.hull==prior.hull and e.lots==prior.lots and e.gear.bait==85 and e.gear.candles==28 and e.gear.charcoal==7 and e.pantry.bag.size()==1 and e.pantry.bag.values()[0].origin_zone=="Great Lakes" and g.p==old.get_value("ship","p") and e.packages.size()==prior.seafaring.packages.size()
	g.active=true
	valid=valid and g.write_save() and g.read_save() and e.money==prior.money+3 and e.lots==prior.lots
	var backup:=target.get_base_dir().path_join("before-inventory-"+digest+".backup")
	valid=valid and FileAccess.get_sha256(backup)==digest and FileAccess.get_sha256(target)==digest
	print("MIGRATION_FROM_RELEASE ",valid);g.free();quit(int(not valid))
