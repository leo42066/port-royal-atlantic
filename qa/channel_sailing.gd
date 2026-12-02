extends SceneTree
var g
var failures:=0
func _initialize():call_deferred("run")

func bank_side(center:Vector2,normal:Vector2) -> Vector2:
	for d in range(4,2801,4):
		if g.atlas.height_at(center+normal*d)>-.6:
			return center+normal*maxi(0,d-16)
	return Vector2.INF

func drive(at:Vector2, bearing:float, sheet:float)->float:
	g.p=at;g.clock=120.;g.speed=0.;g.turn=0.;g.heading=bearing;g.sail=1.;g.trim=sheet
	g.navigation_remainder=Vector2.ZERO;g.push_off_velocity=Vector2.ZERO
	# Controlled polar measurement: identical water position, heading and weather for every hull tick.
	for step in 250:
		g.p=at;g.clock=120.;g._physics_process(.1)
	return g.speed*1.94384

func run():
	seed(1691)
	g=load("res://voyage.tscn").instantiate();root.add_child(g);g.new_game(1,0,0)
	g.set_physics_process(false);g.set_process(false);g.inspecting=true
	g.tied=false;g.anchored=false;g.helm=true;g.ashore=false;g.muted=true
	g.weather.configure(1691)
	var route=g.atlas.route(1,0)
	var midpoints=[route[1].lerp(route[2],.36),route[1].lerp(route[2],.85),route[2].lerp(route[3],.46)]
	for i in midpoints.size():
		var mid:Vector2=midpoints[i]
		var axis:Vector2=(route[3]-route[2] if i==2 else route[2]-route[1]).normalized()
		var middle=g.weather.conditions(mid,120.)
		var wind_dir:float=middle.bearing
		var course:=atan2(axis.x,-axis.y)
		print("leg ",i," heading %.1f deg, wind from %.1f deg"%[rad_to_deg(course),rad_to_deg(wind_dir)])
		for place:Vector2 in [bank_side(mid,axis.orthogonal()),mid,bank_side(mid,-axis.orthogonal())]:
			if not place.is_finite():
				print("open on this side");continue
			var w=g.weather.conditions(place,120.)
			var heading_test:float=wind_dir+deg_to_rad(55.)
			print(" %.1f m off centre, depth %.2f m, wind %.2f kn, along channel %.2f kn, close reach %.2f kn"%[
				(place-mid).dot(axis.orthogonal()),-g.atlas.height_at(place),w.speed_mps*1.94384,
				drive(place,course,.14),drive(place,heading_test,.14)])
		for relative:float in [0.,30.,40.,45.,50.,55.,70.,110.]:
			var speed:=drive(mid,wind_dir+deg_to_rad(relative),clampf((deg_to_rad(relative)-.48)/2.58,.0,1.))
			print(" polar %.0f deg %.2f kn"%[relative,speed])
		# Sail unpinned from the middle on each tack using normal hull physics.
		for tack in [-1,1]:
			g.p=mid;g.heading=wind_dir+tack*deg_to_rad(53.);g.speed=0.;g.turn=0.;g.clock=120.;g.sail=1.;g.trim=.14;g.navigation_remainder=Vector2.ZERO
			for step in 180:g._physics_process(.1)
			var speed_made:float=g.speed*1.94384
			var sailed:float=g.p.distance_to(mid)
			print(" free tack %d, %.1f m in 18 s, %.2f kn"%[tack,sailed,speed_made])
			if speed_made<1. or sailed<6.:failures+=1
	print("SAILING FINISHED ",failures)
	g.queue_free();await process_frame;quit(1 if failures else 0)
