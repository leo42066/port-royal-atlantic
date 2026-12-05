extends SceneTree
## Walk all surveyed streets with normal free-walk input. A new run starts at
## each street or pier. Within a run every movement goes through voyage.walk.
var game
var failures:=0
var distance:=0.
var roads:=0
var entered:=0

func _initialize():call_deferred("run")

func advance(target:Vector2)->bool:
	var delta:Vector2=target-game.foot
	if delta.length()<.012:return true
	game.yaw=Vector2.UP.angle_to(delta)
	var before:Vector2=game.foot
	game.walk(minf(.12,delta.length()/3.7))
	distance+=game.foot.distance_to(before)
	return (target-game.foot).length()+.01<delta.length()

func free_at(h,p:Vector2)->bool:
	return h.accessible(p) and not h.person_blocks(p,p)

# A resident standing in the road can be walked around on the same street.
func leg(h,goal:Vector2)->bool:
	var at:Vector2=game.foot
	var target:=goal
	if not free_at(h,target):
		var closest:=INF
		for r in [.55,1.,1.4]:
			for i in 12:
				var near:=goal+Vector2.RIGHT.rotated(i*TAU/12.)*float(r)
				if free_at(h,near) and near.distance_to(at)<closest:
					target=near;closest=near.distance_to(at)
			if is_finite(closest):break
	for step in ceili(at.distance_to(target)*6)+12:
		if game.foot.distance_to(target)<.06:return true
		if advance(target):continue
		var lattice:Vector2=game.foot
		var start:=Vector2i.ZERO
		var queue:Array[Vector2i]=[start];var parent:Dictionary={start:start}
		var finish:=start;var index:=0
		while index<queue.size():
			var cell:=queue[index];index+=1
			if (lattice+Vector2(cell)*.5).distance_to(target)<.46:finish=cell;break
			for d in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
				var next:Vector2i=cell+d
				if parent.has(next) or (next-start).length()>maxf(24.,lattice.distance_to(target)*2.+12.):continue
				var mid:=lattice+Vector2(cell+next)*.25
				if not free_at(h,lattice+Vector2(next)*.5) or not free_at(h,mid):continue
				parent[next]=cell;queue.append(next)
		if finish==start:return false
		var chain:Array[Vector2]=[]
		while finish!=start:
			chain.push_front(lattice+Vector2(finish)*.5);finish=parent[finish]
		for waypoint in chain:
			for sub in 4:
				if game.foot.distance_to(waypoint)<.05:break
				if not advance(waypoint):return false
	return false

func run():
	game=load("res://voyage.tscn").instantiate();root.add_child(game)
	game.new_game(0,0,0);game.set_process(false);game.set_physics_process(false)
	game.ashore=true;game.helm=false
	var event:=InputEventKey.new();event.keycode=KEY_W;event.physical_keycode=KEY_W;event.pressed=true
	Input.parse_input_event(event);Input.flush_buffered_events()
	var archive:=ZIPReader.new();archive.open("res://data/town_streets.zip")
	var frames:Dictionary=JSON.parse_string(archive.read_file("frames.json").get_string_from_utf8())
	for id in game.atlas.ports.size():
		if OS.has_environment("WALK_PORT") and id!=int(OS.get_environment("WALK_PORT")):continue
		game.last_port=id;game.ocean.stream_at(game.atlas.ports[id].p)
		var h=game.ocean.harbors[id]
		var bad:=0;var blank:=0
		var pattern=int(game.atlas.ports[id].get("template",id))
		var map:=Image.new();map.load_png_from_buffer(archive.read_file("%d.png"%pattern))
		var f:Array=frames[str(pattern)]
		for road in h.plan.roads:
			var pts:Array=road[3];game.foot=Vector2(pts[0][0],pts[0][1]);roads+=1
			for j in range(1,pts.size()):
				var old:=Vector2(pts[j-1][0],pts[j-1][1]);var end:=Vector2(pts[j][0],pts[j][1])
				var n:=maxi(1,ceili(old.distance_to(end)/.8))
				for k in n:
					var xy:=old.lerp(end,k/float(n))
					var pixel:=Vector2i(((xy-Vector2(f[0],f[1]))/Vector2(f[2],f[3])*Vector2(map.get_size())).floor())
					var color:=map.get_pixelv(pixel)
					if maxf(color.r,color.g)<.36:blank+=1
				if not leg(h,end):
					print("Retry after residents move at ",end," accessible ",h.accessible(end)," resident ",h.person_blocks(end,end))
					h.animate(37.,Vector3(end.x,2.,end.y))
					if leg(h,end):continue
					print("Blocked ",id," ",road[0]," at ",game.foot," toward ",end);bad+=1;break
		var visits:=0
		for role in ["shop","office","receiving","yard"]:
			game.foot=h.PIER
			var target:Vector2=h.service(role)
			var steps=[Vector2(-h.plan.L-7,0),Vector2(-h.plan.L-7,target.y),target]
			var okay:=true
			for pos in steps:
				if not leg(h,pos):
					print("Door approach blocked ",id," ",role," at ",game.foot," to ",pos)
					okay=false;break
			if okay and h.room_at(game.foot)==role:visits+=1
			elif okay:print("Door wrong room ",id," ",role," at ",game.foot)
		var jars:=0
		for node in h.get_children():
			if str(node.name).begins_with("ProvisionJars"):jars+=node.multimesh.instance_count
		print("Port ",id," ",game.atlas.ports[id].name," | streets ",h.plan.roads.size()," blocked ",bad," missing paint ",blank," | doors ",visits," jars ",jars)
		failures+=bad+blank+4-visits+int(jars!=27);entered+=visits
		await process_frame
	event.pressed=false;Input.parse_input_event(event);Input.flush_buffered_events()
	print("Port walks: ",roads," streets, ",entered," rooms, ",roundi(distance)," metres, ",failures," failures")
	game.queue_free();await process_frame;quit(1 if failures else 0)
