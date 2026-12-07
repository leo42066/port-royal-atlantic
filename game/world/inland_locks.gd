extends Node3D
const Sites=preload("res://world/inland_locks.json")
const ChartProjection=preload("res://world/chart_projection.gd")
const Fleet=preload("res://fleet.gd")
const LENGTH:=48.
const HALF_WIDTH:=8.5
const LANE_GAP:=20.
const STREAM_DISTANCE:=750.
var host
var sites:Dictionary={}
var nearby:Array=[]
var last_scan:=Vector2.INF
var progress:Dictionary={}
var gates:Dictionary={}
var fixtures:Dictionary={}
var wall_material:=StandardMaterial3D.new()
var gate_material:=StandardMaterial3D.new()
var water_material:=StandardMaterial3D.new()

func setup(game):
	host=game
	wall_material.albedo_color=Color("#6e7066")
	gate_material.albedo_color=Color("#bba98c")
	gate_material.albedo_texture=preload("res://art/surfaces/brown_planks_03_diff_1k.jpg")
	gate_material.uv1_triplanar=true
	gate_material.uv1_scale=Vector3.ONE*.38
	var stone:=Image.new()
	if stone.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://americas/ashlar.dat"))==OK:
		stone.generate_mipmaps()
		wall_material.albedo_texture=ImageTexture.create_from_image(stone)
		wall_material.uv1_triplanar=true
		wall_material.uv1_scale=Vector3.ONE*.32
	water_material.albedo_color=Color("#344d50")
	water_material.roughness=.20
	for row in Sites.data:
		var s:Dictionary=row.duplicate()
		var angle:=deg_to_rad(float(s.upstream_bearing))
		s.axis=Vector2(sin(angle),-cos(angle))
		s.cross=Vector2(-s.axis.y,s.axis.x)
		s.center=ChartProjection.point(s.latitude,s.longitude)+s.axis*float(s.offset_m)
		sites[s.id]=s

func stream(at:Vector2):
	if at.distance_squared_to(last_scan)<6400.:return
	last_scan=at
	nearby.clear()
	for s in sites.values():
		if at.distance_squared_to(s.center)<STREAM_DISTANCE*STREAM_DISTANCE:
			nearby.append(s)
			if not fixtures.has(s.id):
				fixtures[s.id]=make_fixture(s)
		elif fixtures.has(s.id):
			fixtures[s.id].queue_free()
			fixtures.erase(s.id)

func reset():
	progress.clear()
	gates.clear()
	last_scan=Vector2.INF

func restore(saved:Dictionary):
	reset()
	for key in saved.get("gates",{}):
		if sites.has(str(key).get_slice("/",0)):gates[key]=saved.gates[key]
	var transit:Dictionary=saved.get("progress",{})
	if sites.has(transit.get("site","")):progress=transit.duplicate(true)

func snapshot()->Dictionary:
	return {"gates":gates.duplicate(true),"progress":progress.duplicate(true)}

func edge(s:Dictionary,index:int)->float:return (index-.5*int(s.steps))*LENGTH
func lane_at(s:Dictionary,x:float)->int:return 0 if s.lanes==1 or x<0. else 1
func axis_x(s:Dictionary,lane:int)->float:return (lane-.5*(int(s.lanes)-1))*LANE_GAP
func key(s:Dictionary,lane:int,cell:int)->String:return "%s/%d/%d"%[s.id,lane,cell]
func coordinates(at:Vector2,s:Dictionary)->Vector2:
	var delta:Vector2=at-s.center
	return Vector2(delta.dot(s.cross),delta.dot(s.axis))
func match_cell(s:Dictionary,lane:int,cell:int)->bool:
	return progress.get("site","")==s.id and progress.lane==lane and progress.cell==cell
func level(s:Dictionary,lane:int,cell:int)->float:
	var fill:float=gates.get(key(s,lane,cell),0.)
	if match_cell(s,lane,cell) and progress.phase=="cycling":
		fill=progress.fraction if progress.direction==1 else 1.-float(progress.fraction)
	return (cell+fill)*float(s.lift_m)
func raised_surface(at:Vector2)->float:
	for s in nearby:
		var local:=coordinates(at,s)
		var lane:=lane_at(s,local.x)
		if absf(local.x-axis_x(s,lane))>HALF_WIDTH:continue
		if local.y<edge(s,0) or local.y>edge(s,s.steps)+45.:continue
		if local.y>edge(s,s.steps):return float(s.lift_m)*int(s.steps)*(1.-smoothstep(0.,45.,local.y-edge(s,s.steps)))
		var cell:=clampi(floori((local.y-edge(s,0))/LENGTH),0,int(s.steps)-1)
		return level(s,lane,cell)
	return NAN

func gate_open(s:Dictionary,lane:int,gate:int)->bool:
	if progress.get("site","")!=s.id or progress.lane!=lane:return false
	var step:int=progress.cell
	if progress.phase=="enter":return gate==(step if progress.direction==1 else step+1)
	if progress.phase=="exit":return gate==(step+1 if progress.direction==1 else step)
	return false

func contact(at:Vector2,heading:float)->bool:
	var forward:=Vector2(sin(heading),-cos(heading))
	var hull:int=host.econ.hull
	for s in nearby:
		var local:=coordinates(at,s)
		if absf(local.y)>edge(s,s.steps)+30. or absf(local.x)>36.:continue
		var lane:=lane_at(s,local.x)
		var x:float=absf(local.x-axis_x(s,lane))
		var across:=absf(forward.dot(s.cross))
		var along:=absf(forward.dot(s.axis))
		var beam:float=.5*(across*Fleet.LENGTH[hull]+along*Fleet.BEAM[hull])
		var reach:float=.5*(along*Fleet.LENGTH[hull]+across*Fleet.BEAM[hull])
		if absf(local.y)<edge(s,s.steps)+reach and absf(x-(HALF_WIDTH+1.))<beam+1.:return true
		if x>=HALF_WIDTH+beam:continue
		for gate in range(int(s.steps)+1):
			if absf(local.y-edge(s,gate))<reach+.45 and not gate_open(s,lane,gate):return true
	return false

func approach()->Dictionary:
	if host.tied or host.ashore or not host.helm:return {}
	for s in nearby:
		var local:=coordinates(host.p,s)
		var lane:=lane_at(s,local.x)
		if absf(local.x-axis_x(s,lane))>HALF_WIDTH:continue
		for direction:int in [1,-1]:
			var gap:float=(edge(s,0 if direction==1 else s.steps)-local.y)*direction
			var bow:=Vector2(sin(host.heading),-cos(host.heading))
			if gap>=0. and gap<=52. and bow.dot(s.axis)*direction>.45:return {"site":s.id,"lane":lane,"cell":0 if direction==1 else int(s.steps)-1,"direction":direction,"phase":"enter","fraction":0.}
	return {}
func notice()->String:
	if not progress.is_empty():
		var s:Dictionary=sites[progress.site]
		match progress.phase:
			"enter":return s.name+" · Sail into the chamber, stop near its centre and press F"
			"cycling":return s.name+" · Gates shut · water level changing"
			"exit":return s.name+" · Exit gate open"
	var approach_data:=approach()
	return "" if approach_data.is_empty() else sites[approach_data.site].name+" · F request passage"
func take()->bool:
	if not host.helm:return false
	if progress.is_empty():
		progress=approach()
		if progress.is_empty():return false
		var s:Dictionary=sites[progress.site]
		gates[key(s,progress.lane,progress.cell)]=0. if progress.direction==1 else 1.
		return true
	if progress.phase!="enter":return true
	var s:Dictionary=sites[progress.site]
	var local:=coordinates(host.p,s)
	var half_length:float=Fleet.LENGTH[host.econ.hull]*.5
	if absf(local.y-(edge(s,progress.cell)+LENGTH*.5))>LENGTH*.5-half_length-1. or absf(host.speed)>.55:
		host.ui.message("Bring the hull fully inside and ease to a stop.")
		return true
	progress.phase="cycling"
	host.speed=0.
	host.turn=0.
	host.push_off_velocity=Vector2.ZERO
	host.navigation_remainder=Vector2.ZERO
	return true
func cycling()->bool:return progress.get("phase","")=="cycling"
func advance(dt:float):
	if progress.is_empty():return
	var s:Dictionary=sites[progress.site]
	var local:=coordinates(host.p,s)
	if progress.phase=="enter" and (absf(local.y)>edge(s,s.steps)+65. or absf(local.x-axis_x(s,progress.lane))>25.):
		progress.clear()
		return
	if cycling():
		progress.fraction=minf(1.,float(progress.fraction)+dt/maxf(12.,float(s.lift_m)*3.))
		if progress.fraction>=1.:
			gates[key(s,progress.lane,progress.cell)]=1. if progress.direction==1 else 0.
			progress.phase="exit"
			var next:int=progress.cell+progress.direction
			if next>=0 and next<s.steps:gates[key(s,progress.lane,next)]=0. if progress.direction==1 else 1.
	elif progress.phase=="exit":
		var out_gate:int=progress.cell+(1 if progress.direction==1 else 0)
		if (local.y-edge(s,out_gate))*int(progress.direction)>Fleet.LENGTH[host.econ.hull]*.5+.75:
			progress.cell+=progress.direction
			if progress.cell<0 or progress.cell>=s.steps:progress.clear()
			else:
				progress.phase="enter"
				progress.fraction=0.
func box(parent:Node3D,size:Vector3,at:Vector3,material:Material)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=material
	parent.add_child(part)
	part.position=at
	return part
func make_fixture(s:Dictionary)->Node3D:
	var group:=Node3D.new()
	add_child(group)
	group.position=Vector3(s.center.x,0.,s.center.y)
	group.rotation.y=atan2(s.axis.x,s.axis.y)
	# The local X axis points to the opposite side of chart cross for this orientation.
	var top:float=s.lift_m*s.steps+1.4
	for side in range(int(s.lanes)+1):
		var x:float=-axis_x(s,0)+HALF_WIDTH+1.
		if side==int(s.lanes):x=axis_x(s,0)-HALF_WIDTH-1.
		elif side>0:x=0.
		box(group,Vector3(2.,top+4.,LENGTH*int(s.steps)),Vector3(x,(top-4.)*.5,0.),wall_material)
	for lane in int(s.lanes):
		var x:float=-axis_x(s,lane)
		for cell in int(s.steps):
			var water:=box(group,Vector3(HALF_WIDTH*2.,.12,LENGTH),Vector3(x,0.,edge(s,cell)+LENGTH*.5),water_material)
			water.name="Water_%d_%d"%[lane,cell]
		for gate in range(int(s.steps)+1):
			var gate_top:float=minf(top,maxi(1,gate+1)*float(s.lift_m)+1.4)
			for side:int in [-1,1]:
				var hinge:=Node3D.new()
				group.add_child(hinge)
				hinge.name="Gate_%d_%d_%s"%[lane,gate,"L" if side==-1 else "R"]
				hinge.position=Vector3(x+side*HALF_WIDTH,0.,edge(s,gate))
				box(hinge,Vector3(HALF_WIDTH+.12,gate_top+3.,.65),Vector3(-side*HALF_WIDTH*.5,(gate_top-3.)*.5,0.),gate_material)
		# Connect the raised upper reach to the compressed world's level water.
		var rise:float=s.lift_m*s.steps
		for part in 12:
			var first:=45.*part/12.
			var last:=45.*(part+1)/12.
			var a:=rise*(1.-smoothstep(0.,45.,first))
			var b:=rise*(1.-smoothstep(0.,45.,last))
			var ramp:=box(group,Vector3(HALF_WIDTH*2.,.12,Vector2(last-first,b-a).length()+.02),Vector3(x,(a+b)*.5,edge(s,s.steps)+(first+last)*.5),water_material)
			ramp.rotation.x=-atan2(b-a,last-first)
	return group
func draw(dt:float):
	for s in nearby:
		var group:Node3D=fixtures[s.id]
		for lane in int(s.lanes):
			for cell in int(s.steps):
				group.get_node("Water_%d_%d"%[lane,cell]).position.y=level(s,lane,cell)+.005
			for gate in range(int(s.steps)+1):
				var opening:=gate_open(s,lane,gate)
				for side:int in [-1,1]:
					var hinge:Node3D=group.get_node("Gate_%d_%d_%s"%[lane,gate,"L" if side==-1 else "R"])
					hinge.rotation.y=move_toward(hinge.rotation.y,side*(1.53 if opening else .08),dt*.9)
