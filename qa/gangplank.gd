extends SceneTree
## Replays edge entries and lateral landings with the same WASD path as the player.
var game
var crossed:=0
var side_exits:=0
var failures:=0

func _initialize():call_deferred("run")

func key(down:bool):
	var event:=InputEventKey.new()
	event.keycode=KEY_W;event.physical_keycode=KEY_W;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()

func crossing(shore:bool,offset:float,dt:float,side_exit:bool)->bool:
	var plank=game.passage
	game.ashore=shore;game.helm=false;game.below=false;plank.route=plank.FREE
	var axis:=Vector2.RIGHT if shore else Vector2(signf(plank.rail_end.x-plank.deck_end.x),0.)
	if shore:game.foot=plank.pier_end-axis*.22+Vector2(0,offset)
	else:game.deck=plank.deck_end-axis*.22+Vector2(0,offset)
	var held:String=game.econ.carry_id
	var entered:=false
	var shifted:=false
	for i in ceili(12./dt):
		var dir:=axis
		if plank.route==plank.GANGWAY:
			entered=true
			var advance:float=1.-plank.progress if shore else plank.progress
			if advance>.37 and not shifted:
				var old:float=plank.lane
				var inward:float=(1. if old<=0. else -1.)*(cos(game.heading-plank.bearing()) if game.ashore else 1.)
				game.yaw=Vector2.UP.angle_to(Vector2.DOWN if inward>=0. else Vector2.UP)
				game.walk(dt)
				if is_equal_approx(old,plank.lane) or plank.route!=plank.GANGWAY:return false
				shifted=true
			if side_exit and advance>.93:dir=Vector2.DOWN if offset>=0. else Vector2.UP
		elif entered:
			if game.ashore==shore or not shifted or game.econ.carry_id!=held:return false
			var sign_after:float=(1. if offset>=0. else -1.)*cos(game.heading-plank.bearing())
			game.yaw=Vector2.UP.angle_to(Vector2.DOWN if sign_after>0. else Vector2.UP)
			var old_pos:Vector2=game.foot if game.ashore else game.deck
			game.walk(.08)
			var current:Vector2=game.foot if game.ashore else game.deck
			if current.distance_to(old_pos)<.04 or plank.route!=plank.FREE:return false
			if side_exit:side_exits+=1
			else:crossed+=1
			return true
		game.yaw=Vector2.UP.angle_to(dir);game.walk(dt)
	return false

func run():
	game=load("res://voyage.tscn").instantiate();root.add_child(game);game.new_game(0,0,0)
	game.set_process(false);game.set_physics_process(false)
	var book=game.econ
	book.accept(0)
	var box:Dictionary=book.packages.values()[0]
	for hull in 7:
		book.hull=hull;game.build_ship()
		for reverse in [false,true]:
			game.heading=game.atlas.ports[0].angle+(PI if reverse else 0.)
			game.snap_berth();game._process(.03)
			for loaded in [false,true]:
				book.move_piece(box,"hand" if loaded else "staged")
				if (book.carry_id==str(box.uid))!=loaded:push_error("Invalid cargo fixture");quit(1);return
				key(true)
				for shore in [true,false]:
					for offset in [-.49,0.,.49]:
						for side in [true,false]:
							for dt in [1./30.,1./90.]:
								if not crossing(shore,offset,dt,side):
									failures+=1
									if failures<12:print("FAIL ",[hull,reverse,loaded,shore,offset,side,dt]," t=",game.passage.progress," lane=",game.passage.lane," foot=",game.foot," deck=",game.deck)
				key(false)
	print("Gangplank: ",crossed," straight crossings, ",side_exits," side landings, ",failures," failures")
	game.queue_free();await process_frame;quit(1 if failures else 0)
