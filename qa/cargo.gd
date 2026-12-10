extends SceneTree
var g
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,title:String):
	print("PASS " if ok else "FAIL ",title)
	if not ok:failed+=1
func tap(code:Key):
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code;ev.physical_keycode=code;ev.pressed=down
		Input.parse_input_event(ev);Input.flush_buffered_events()
# Start just at the approach and drive normal free-walk input across the passage.
func walk_across(kind:int,from_far:bool) -> bool:
	var path=g.passage
	g._process(.02)
	var dir:Vector2
	if kind==path.GANGWAY and from_far:
		g.foot=path.pier_end+Vector2.LEFT*.12
		dir=Vector2.RIGHT
	elif kind==path.GANGWAY:
		dir=Vector2(signf(path.rail_end.x-path.deck_end.x),0)
		g.deck=path.deck_end-dir*.12
	elif from_far:
		dir=Vector2.DOWN
		g.below_at=path.lower-dir*.12
	else:
		dir=Vector2.UP
		g.deck=path.upper-dir*.12
	g.yaw=Vector2.UP.angle_to(dir)
	var ev:=InputEventKey.new()
	ev.keycode=KEY_W;ev.physical_keycode=KEY_W;ev.pressed=true
	Input.parse_input_event(ev);Input.flush_buffered_events()
	var entered:=false
	for i in 420:
		g.walk(1./60.)
		if path.route==kind:entered=true
		elif entered:break
	var up:=ev.duplicate() as InputEventKey
	up.pressed=false;Input.parse_input_event(up);Input.flush_buffered_events()
	g._process(.02)
	return entered and path.route==path.FREE and (g.ashore!=from_far if kind==path.GANGWAY else g.below!=from_far)

func fetch_at_warehouse() -> String:
	g.foot=g.atlas.service_at(0,"receiving");g._process(.1)
	var staged=g.ocean.harbors[0].loads.get_child(0)
	g.eye.look_at(staged.global_position);tap(KEY_G)
	var uid:String=g.econ.carry_id
	check(walk_across(g.passage.GANGWAY,true) and not g.helm,"walk aboard holding package")
	return uid
func run():
	g=load("res://voyage.tscn").instantiate();root.add_child(g);g.voyage_music.engaged=true;g.muted=true;g.new_game(0,0,0);g.econ.dice.seed=1691;g.econ.offers_by_port.clear();g.econ.make_board(0)
	await physics_frame;await physics_frame
	for hull in 7:
		g.econ.hull=hull;g.build_ship();g._process(.05)
		check(g.interior.occupied.get_child_count()==0 and g.stow.visuals.is_empty() and g.econ.aboard()==0,"empty new ship hull "+str(hull))
	g.econ.hull=0;g.build_ship();await physics_frame;await physics_frame
	tap(KEY_E);check(walk_across(g.passage.GANGWAY,false),"walk ashore empty-handed");g.foot=g.atlas.service_at(0,"office");tap(KEY_F)
	var sample:Dictionary=g.econ.board[0]
	g.desk.list.get_child(0).pressed.emit()
	for b in g.desk.stage.find_children("*","Button",true,false):
		if b.text.begins_with("Sign for"):b.pressed.emit();break
	var lot=g.econ.job(sample.id);tap(KEY_ESCAPE);g._process(.1)
	check(lot.staged==lot.qty and lot.aboard==0 and g.stow.bodies.is_empty() and g.interior.occupied.get_child_count()==0,"signing leaves every piece at Receiving A, including after a draw frame")
	var uid=fetch_at_warehouse()
	check(not uid.is_empty() and lot.hand==1 and lot.aboard==0 and lot.staged==lot.qty-1,"boarding holds exactly one marked package in hand; none placed aboard")
	g.deck=g.passage.upper+Vector2.DOWN*.12;tap(KEY_V);g._process(.7)
	check(walk_across(g.passage.STAIRS,false),"open hatch once and carry first package down steps")
	g.below_at=Vector2(.10,-.38);g.yaw=.19;g.pitch=-.73;g._process(.016)
	var intended:Vector3=g.interior.to_local(g.eye.to_global(Vector3.FORWARD*g.stow.hand_distance))
	tap(KEY_G)
	check(g.econ.carry_id=="" and g.econ.packages[uid].where=="hold" and lot.aboard==1,"carried package released inside hold via hatch")
	if not g.stow.bodies.has(uid):print("drop failed: ",g.ui.toast.text);quit(1);return
	var placed:Vector3=g.econ.packages[uid].at
	check(Vector2(placed.x,placed.z).distance_to(Vector2(intended.x,intended.z))<.001,"free X/Z follows held object within 1 mm")
	for i in 100:await physics_frame
	var settled:Vector3=g.stow.visuals[uid].position
	check(settled.y<placed.y and settled.y>=.12 and absf(g.stow.list_angle)>.0007,"package falls onto hold floor and causes a measurable list while tied")
	g.write_save();g.read_save();g._process(.016);await physics_frame;await physics_frame
	lot=g.econ.job(sample.id)
	check(g.stow.visuals[uid].position.distance_to(settled)<.08 and lot.aboard==1 and lot.staged==lot.qty-1,"same physical placement and no extra freight after reload")
	check(walk_across(g.passage.STAIRS,true),"walk back up without toggling hatch")
	check(walk_across(g.passage.GANGWAY,false),"walk back to the pier")
	var uid2=fetch_at_warehouse()
	# Stop here if the first package obstructs the stair landing. Later checks
	# require the player and the second package to have reached the hold.
	var landing:Vector2=g.passage.lower
	var obstructed:bool=g.stow.blocks_walk(landing+Vector2.DOWN*.45,landing,true)
	var reached:bool=g.passage.hatch_open and walk_across(g.passage.STAIRS,false)
	check(reached,"second trip uses the open hatch")
	if not reached:
		print("CARGO stair landing ",landing," obstructed=",obstructed," first package ",g.stow.visuals[uid].position)
		print("CARGO FINISHED ",failed)
		g.queue_free();await process_frame;quit(1);return
	g.below_at=Vector2(.10,-.38);g.yaw=.19;g.pitch=-.73;g._process(.016)
	# The second package occupies the same X/Z as the first, first with
	# clearance to fall and then with actual contact between the two bodies.
	var dim:Vector3=g.stow.size_of(g.econ.packages[uid2])
	var former=g.stow.visuals[uid].position
	var intended2:Vector3=g.interior.to_local(g.eye.to_global(Vector3.FORWARD*g.stow.hand_distance))
	g.below_at+=Vector2(former.x-intended2.x,former.z-intended2.z)
	g._process(.016)
	g.pitch=-1.24;g._process(.016)
	var intersecting:Vector3=g.interior.to_local(g.eye.to_global(Vector3.FORWARD*g.stow.hand_distance))
	g.below_at+=Vector2(former.x-intersecting.x,former.z-intersecting.z);g._process(.016);tap(KEY_G)
	check(g.econ.carry_id==uid2 and lot.aboard==1,"occupied space refuses release without teleporting or auto-stacking")
	g.pitch=-.23;g._process(.016)
	var above:Vector3=g.interior.to_local(g.eye.to_global(Vector3.FORWARD*g.stow.hand_distance))
	g.below_at+=Vector2(former.x-above.x,former.z-above.z)
	g._process(.016);tap(KEY_G)
	check(g.econ.carry_id=="" and lot.aboard==2,"player can release the second package above the first")
	for i in 140:await physics_frame
	if not g.stow.visuals.has(uid2):
		check(false,"second package present in hold for stack and unloading checks")
		print("CARGO FINISHED ",failed)
		g.queue_free();await process_frame;quit(1);return
	var second:Vector3=g.stow.visuals[uid2].position
	print("CARGO stack ",g.econ.packages[uid].kind," bottom ",g.stow.visuals[uid].position," top ",second," dimensions ",dim)
	check(second.y>g.stow.visuals[uid].position.y+dim.y*.5,"rigid bodies stack through contact and gravity")
	# Play the reported unloading loop in the opposite direction with a real marked box.
	g.eye.look_at(g.stow.visuals[uid2].global_position)
	tap(KEY_G)
	check(g.econ.carry_id==uid2,"pick up the top package for unloading")
	check(walk_across(g.passage.STAIRS,true) and walk_across(g.passage.GANGWAY,false),"hold to pier on foot")
	check(g.econ.carry_id==uid2 and not g.helm,"same package in hand on the pier")
	g.yaw=Vector2.UP.angle_to(Vector2.LEFT);g.pitch=-.72;g._process(.02)
	tap(KEY_G)
	check(g.econ.packages[uid2].where=="shore" and g.econ.carry_id=="","release package on pier")
	print("CARGO FINISHED ",failed)
	g.queue_free();await process_frame;quit(1 if failed else 0)
