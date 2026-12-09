extends RefCounted
# The physics broad phase is populated on the next tick. During restoration,
# project the actual package transforms through the same foot-to-head slice.
const RADIUS=preload("res://hold_floor.gd").RADIUS
var bins:={}
var frame:=-1

func invalidate():
	frame=Engine.get_physics_frames()
	bins.clear()

func edge(points:PackedVector2Array,a:Vector3,b:Vector3):
	if a.y>=.05 and a.y<=1.54:points.append(Vector2(a.x,a.z))
	if is_equal_approx(a.y,b.y):return
	for y in [.05,1.54]:
		var u:float=(y-a.y)/(b.y-a.y)
		if u>0. and u<1.:
			var p:=a.lerp(b,u)
			points.append(Vector2(p.x,p.z))

func build(stow):
	for uid in stow.bodies:
		var box:Dictionary=stow.boxes[uid]
		if box.where!="hold":continue
		var pose:Transform3D=stow.bodies[uid].transform
		pose.origin-=stow.HOLD_OFFSET
		var h:Vector3=stow.size_of(box)*.5
		var ring:=PackedVector3Array()
		if box.kind=="Barrel":
			for i in 40:
				var a:=TAU*i/40.
				ring.append(Vector3(cos(a)*h.x,0,sin(a)*h.x))
		else:
			ring=PackedVector3Array([Vector3(-h.x,0,-h.z),Vector3(h.x,0,-h.z),Vector3(h.x,0,h.z),Vector3(-h.x,0,h.z)])
		var up:=pose.basis.y*h.y
		ring=pose*ring
		var points:=PackedVector2Array()
		for i in ring.size():
			edge(points,ring[i]+up,ring[i-1]+up)
			edge(points,ring[i]-up,ring[i-1]-up)
			edge(points,ring[i]-up,ring[i]+up)
		if points.size()<3:continue
		var poly:=Geometry2D.convex_hull(points)
		var bounds:=Rect2(poly[0],Vector2.ZERO)
		for p in poly:bounds=bounds.expand(p)
		bounds=bounds.grow(RADIUS)
		for x in range(floori(bounds.position.x),floori(bounds.end.x)+1):
			for z in range(floori(bounds.position.y),floori(bounds.end.y)+1):
				var key:=Vector2i(x,z)
				if not bins.has(key):bins[key]=[]
				bins[key].append([bounds,poly])

func blocked(stow,at:Vector2)->bool:
	if bins.is_empty():build(stow)
	for entry in bins.get(Vector2i(at.floor()),[]):
		if not entry[0].has_point(at):continue
		var poly:PackedVector2Array=entry[1]
		if Geometry2D.is_point_in_polygon(at,poly):return true
		for i in range(1,poly.size()):
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,poly[i-1],poly[i]))<RADIUS*RADIUS:return true
	return false
