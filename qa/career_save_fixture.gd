extends SceneTree
# Execute against the shipped 8.2 PCK. Build a genuinely old career with an active contract.
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(0,0,2)
	g.set_process(false);g.set_physics_process(false)
	var e=g.econ;e.money=713.5;e.gear.bait=291;e.gear.pole=true;e.gear.candles=9;e.gear.charcoal=3
	var offer:Dictionary=e.board[0];offer.qty=3;offer.service=true;offer.barrels=2;offer.fee=84;e.accept(0)
	var stored:Dictionary=e.packages.values()[0];stored.at=Vector3(0,.45,0);e.move_piece(stored,"hold")
	var fish:String=e.pantry.add("Lake trout",752,40.);e.pantry.bag[fish].origin_zone="Great Lakes"
	e.gear.catch_record={"Lake trout":7}
	e.gear.voyages=[{"from":1,"to":0,"m":1852.,"start":630.,"end":870.,"east":110.,"delivered":1,"earnings":35,"contracts":[],"longest_freight_nm":7.,"discovery":false}]
	var saved:bool=g.write_save("manual")
	var dest:=OS.get_environment("PRA_MIGRATION_FIXTURE")
	if saved:saved=DirAccess.copy_absolute(ProjectSettings.globalize_path(g.profiles.current+"/resume.cfg"),dest)==OK
	print("8.2 FIXTURE ",saved)
	g.free();await process_frame;quit(int(not saved))
