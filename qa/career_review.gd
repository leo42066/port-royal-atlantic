extends SceneTree
const Ledger=preload("res://career/ledger.gd")
var out:String=OS.get_environment("PRA_CAPTURES")
func _initialize():call_deferred("run")
func capture(name:String):
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img.save_png(out.path_join(name+".png"))!=OK:quit(2)
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.inspecting=true;g.new_game(0,0,2)
	g.muted=true;g.set_process(false);g.set_physics_process(false);g._process(.016)
	g.ui.toast.hide()
	var e=g.econ;var dest:int=Ledger.yard_index(g.atlas,"Boston")
	var lot:Dictionary=e.board[0];lot.qty=2;lot.service=true;lot.barrels=1;lot.origin=0;lot.dest=dest;lot.bonus=0;lot.fee=101;lot.lb=85
	var id:int=lot.id;e.accept(0)
	e.career.reputations["Caribbean"]={"points":294}
	g.open_desk("manifest");g.desk_cmd("book_page","fishing_guide")
	await capture("Fishing-Guide")
	g.desk.list.get_parent().ensure_control_visible(g.desk.list.get_child(g.desk.list.get_child_count()/2))
	await capture("Fishing-Guide-continued")
	g.resume();g.last_port=dest;g.p=g.atlas.ports[dest].p;g.snap_berth();g._process(.016);g.go_ashore()
	var bay:Dictionary=g.atlas.ports[dest].city.waterfront.receiving
	g.foot=bay.front+Vector2(-1.,-1.).rotated(bay.get("yaw",0.));g._process(.016);g.ui.toast.hide()
	if not g.atlas.at_receiving(dest,g.foot):quit(4);return
	var doorway:Vector2=g.atlas.at(dest,bay.front)
	g.eye.look_at(Vector3(doorway.x-g.chart_origin.x,g.eye.global_position.y-.08,doorway.y-g.chart_origin.z))
	var box:Dictionary=e.packages[str(id)+"/0"];e.move_piece(box,"hand");e.deliver(box,dest)
	var last:Dictionary=e.packages[str(id)+"/1"];e.move_piece(last,"hand")
	g.ui.message("Delivering the final package at Boston");g.ui.tick(.016)
	DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
	for i in 120:
		if i==18:
			g.ui.message(g.stow.handle());g.ui.tick(.016)
		await process_frame;await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img.save_jpg(out.path_join("frames/frame-%03d.jpg"%i),.91)!=OK:quit(2);return
	if e.career.points("Caribbean")!=300:quit(3);return
	g.career_journal.reset_receipts();g.menu("pause");g.menu_cmd("reputation")
	await capture("Regional-Reputation")
	g.menu_cmd("statistics");g.career_journal.select_group("Freight");await capture("Career-Statistics")
	g.career_journal.select_group("Fishing");await capture("Career-Statistics-Fishing")
	print("CAREER VISUALS complete");g.free();await process_frame;quit()
