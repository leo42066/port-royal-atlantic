extends RefCounted
const Gear=preload("res://fishing/gear.gd")
const CHARGE=3.2
const GRAVITY=9.81
# Model dimensions to LineOut. These coefficients are playtest tuning, not inventory weights.
const STIFFNESS=[9.1,11.6,15.3,18.2]
const IDEAL_G=[9.,18.,34.,52.]
const MASSES={"Earthworm":2.,"InsectLarva":1.,"SmallMinnow":6.,"LargeMinnow":18.,"BreadDough":4.,"ChickenLiver":10.,"SalmonRoe":4.,"SeaWorm":3.,"ShrimpPieces":5.,"WholeShrimp":13.,"CrabPieces":12.,"SquidStrips":10.,"WholeSquid":46.,"CutHerring":22.,"AtlanticHerring":75.,"EuropeanPilchard":42.,"Ballyhoo":63.,"FlyingFish":91.,"FeatherJig":8.,"MetalSpoon":17.,"HeavyJig":46.,"WoodenMinnow":14.,"WetFly":1.,"TrollingFeather":28.}
const LEADER_G={"FloatLeader":.4,"BottomLeader":1.6,"CastLeader":.8,"TrollLeader":2.8}
const LINK_G={"BarrelSwivel":.75,"SplitRing":.42,"SnapLink":.95,"ThreeWay":1.9}
var triangles:={}
var hull:=0

static func mass(s:Dictionary)->float:
	var total:float=MASSES.get(s.bait,0.)+LINK_G.get(s.swivel,0.)+LEADER_G.get(s.leader,0.)
	total+=[0.,.35,.79,1.4,2.8][Gear.rank(s.hook)]
	var id:String=s.float if s.method==0 else s.sinker if s.method==1 else ""
	if id!="":total+=float(Gear.D.data.stock[id].spec.get_slice(" ",0))
	return maxf(total,1.)

static func horizontal(f:Dictionary,t:float)->Vector2:
	# Linear air drag relative to the moving air, integrated over flight time.
	return f.velocity*t+(f.air-f.velocity)*(t-(1.-exp(-f.k*t))/f.k)

static func point(f:Dictionary,t:float)->Vector3:
	var d:=horizontal(f,t)
	return f.release+Vector3(d.x,t*(f.up-.5*GRAVITY*t),d.y)

static func solve(g,s:Dictionary,seconds:float)->Dictionary:
	var ray:Vector3=-g.eye.global_basis.z
	var aim:=Vector2(ray.x,ray.z).normalized()
	var power:=clampf(seconds/CHARGE,0.,1.)
	var rod:=Gear.rank(s.rod)-1
	var line:=maxi(0,Gear.rank(s.line)-1)
	var weight:=mass(s)
	var ratio:float=weight/IDEAL_G[rod]
	var flex:=sqrt(2.*sqrt(ratio)/(1.+ratio))
	var diameter:float=Gear.GAUGE[line]
	var density:=diameter*diameter*.84
	var launch:float=STIFFNESS[rod]*sqrt(Gear.ROD_M[rod])*flex
	launch/=1.+density*2.5/sqrt(weight)
	var speed:float=lerpf(1.25,launch,pow(power,1.24))
	var angle:=clampf(.55+.62*asin(clampf(ray.y,-1.,1.))+.12*power,-.54,1.13)
	var drift:=Vector2(-sin(g.from),cos(g.from))
	var air:Vector2=drift*g.wind_speed
	var boat:=Vector2.ZERO
	if not g.ashore and not g.anchored and not g.tied:
		boat=Vector2(sin(g.heading),-cos(g.heading))*g.speed+g.push_off_velocity+air*.0095
	var origin:Vector3=g.eye.global_position+g.chart_origin
	var launch_at:=origin+Vector3(aim.x,.0,aim.y)*(.42+.27*power)+Vector3.UP*(.18+.48*power)
	var resistance:float=clampf((.26+diameter*.24+(.1 if s.method==0 else 0.))/sqrt(weight),.028,.39)
	var f:={"release":launch_at,"velocity":aim*speed*cos(angle)+boat,"up":speed*sin(angle),"air":air,"k":resistance,"boat":boat,"power":power}
	var surface:=0.
	var time:=0.
	var target:=Vector2.ZERO
	for i in 3:
		time=(f.up+sqrt(maxf(0.,f.up*f.up+2.*GRAVITY*(launch_at.y-surface))))/GRAVITY
		target=Vector2(launch_at.x,launch_at.z)+horizontal(f,time)
		surface=g.ocean.wave(target,g.clock+time,g.storm)
	f.time=maxf(.1,time)
	f.target=target
	f.length=Vector2(origin.x,origin.z).distance_to(target)
	f.aim_ok=ray.y<=.66 and not aim.is_zero_approx()
	return f

# Narrow phase follows the visible assemblies, including the current sheet angle.
# Build a triangle index lazily and only inspect nearby surfaces on release.
func intersects_ship(ship:Node3D,path:PackedVector3Array)->bool:
	var bounds:=AABB(path[0],Vector3.ZERO)
	for pt in path:bounds=bounds.expand(pt)
	bounds=bounds.grow(.035)
	for part:MeshInstance3D in ship.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.mesh is ArrayMesh:continue
		var box:=part.mesh.get_aabb()
		if not bounds.intersects(part.global_transform*box):continue
		var inv:=part.global_transform.affine_inverse()
		var start:Vector3=inv*path[0]
		for j in range(1,path.size()):
			var end:Vector3=inv*path[j]
			if box.intersects_segment(start,end)!=null:
				var mesh:=part.mesh
				if not triangles.has(mesh):
					if triangles.size()>=48:triangles.erase(triangles.keys()[0])
					triangles[mesh]=mesh.generate_triangle_mesh()
				var shape:TriangleMesh=triangles[mesh]
				if shape and not shape.intersect_segment(start,end).is_empty():return true
			start=end
	return false

func blocked(g,f:Dictionary)->String:
	if g.vessel.get_instance_id()!=hull:
		hull=g.vessel.get_instance_id();triangles.clear()
	var world:=PackedVector3Array([g.eye.global_position])
	var deck:=world.duplicate()
	var port=g.ocean.harbors.get(g.closest)
	var steps:=clampi(ceili(f.length/.9),10,120)
	for j in range(steps+1):
		var t:float=f.time*j/steps
		var pos:=point(f,t)
		var at:=Vector2(pos.x,pos.z)
		if g.atlas.height_at(at)>pos.y:return "Land in the cast path."
		if port and at.distance_squared_to(g.atlas.ports[g.closest].p)<180000.:
			var here:Vector2=g.atlas.local_at(g.closest,at)
			if pos.y<1.48 and (port.on_pier(here) or port.on_apron(here)):return "Dock in the cast path."
			if pos.y<port.walkway_height(here) and is_finite(port.walkway_height(here)):return "Walkway in the cast path."
			if port.room_at(here)!="":return "Building in the cast path."
		world.append(pos-g.chart_origin)
		deck.append(pos-g.chart_origin-Vector3(f.boat.x,0.,f.boat.y)*t)
	if intersects_ship(g.vessel,deck):return "Cast obstructed by the ship. Aim clear of the rigging."
	for ship in g.traffic.visuals.values():
		if is_instance_valid(ship) and ship.visible and ship.global_position.distance_to(g.eye.global_position)<f.length+48. and intersects_ship(ship,world):
			return "Another vessel is in the cast path."
	return ""
