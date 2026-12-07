extends SceneTree
func _initialize():call_deferred("test")
func test():
	var a=load("res://atlas.gd").new();a.setup()
	var book=load("res://freight_book.gd").new();book.initialize(a)
	var fleet=load("res://traffic.gd").new();root.add_child(fleet);fleet.setup(a,book)
	var bad=0
	var calls=0
	for ship in fleet.catalog:
		if maxi(ship.a,ship.b)<49:continue
		var lane=fleet.track(ship)
		for reverse in range(2):
			var leg=ship.duplicate()
			if reverse:leg.a=ship.b;leg.b=ship.a
			fleet.prepare(leg,lane)
			leg.phase="warp_in";leg.distance=lane.length-fleet.berth(leg,lane,false).warp
			for i in 600:
				fleet.move_merchant(leg,lane,444,Vector2(3,1),1.)
				if leg.phase=="berthed":break
			if leg.phase!="berthed":bad+=1
			calls+=1
		for j in range(1,lane.points.size()):
			if not a.world.small_clear(lane.points[j-1],lane.points[j],a):print("TRAFFIC shoal ",ship.a," ",ship.b," segment ",j);bad+=1;break
	print("TRAFFIC ",fleet.catalog.size(), " lane templates, ",calls," arrivals, ",bad," failures")
	if calls!=2*a.world.mesh.traffic.size():bad+=1
	var ice=load("res://world/ice.gd").new();root.add_child(ice)
	var n=0
	for z in range(-96,-73,4):
		ice.stream(Vector2(50900,z*1000),a)
		for part in ice.field.values():
			if ice.blocked(part.point+Vector2(50,0),part.point):n+=1
	ice.stream(Vector2.ZERO,a)
	print("ICE contacts ",n," Jamaica ",ice.field.size())
	if n==0 or ice.field.size():bad+=1
	quit(int(bad!=0))
