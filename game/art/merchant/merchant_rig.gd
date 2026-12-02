extends Node3D
const HULL=preload("res://art/merchant/merchant_structure.glb")
const CANVAS=preload("res://art/ketch/ketch_canvas.glb")
const CLOTH=preload("res://art/ketch/ketch_canvas.gdshader")
var cut_plan=[0,1,0,1,2,0]
const PANELS=["MainCourse","MainTopsail","LateenMizzen"]
const SPARS=["CourseYard","TopsailYard","LateenYard"]
var pivot_plan=[Vector3(0,12.55,-6.),Vector3(0,18.05,-6.205),Vector3(0,14.41,.66),Vector3(0,20.97,.455),Vector3(0,5.58,7.2),Vector3(0,4.73,-14.54)]
var sail_size=[Vector3(1.23,1.38,1.18),Vector3(1.25,1.54,1.18),Vector3(1.46,1.63,1.37),Vector3(1.43,1.84,1.32),Vector3(1.18,1.45,1.48),Vector3(.57,.45,.54)]
const OFFSET=[Vector3(0,0,-.38),Vector3(0,0,-.29),Vector3.ZERO]
const Z=[-12.,-11.4,-10.3,-8.8,-7.,-5.,-2.,1.,4.,6.5,9.,11.,11.8]
const W=[.055,.88,1.74,2.52,3.05,3.37,3.49,3.50,3.42,3.23,2.90,2.54,2.43]
const CAT=Vector3(-3.10,3.06,-8.52)
var yards:Array[Node3D]=[]
var cloth:Array=[]
var ropes:Array[MeshInstance3D]=[]
var covers:Array[Node3D]=[]
var compass:Node3D
var anchor:Node3D
var rudder:Node3D
var staff:Node3D
var hatch_target:=0.
var hatch_angle:=0.
var helm_angle:=0.
var in_cabin:=false
var paid_out:=false
var ground_point:=Vector3.ZERO

func hull_scene()->PackedScene:return HULL
func fitting(p:Vector3)->Vector3:return p
func cloth_texture(_i:int,material:StandardMaterial3D)->Texture2D:return material.albedo_texture
func sheet_yard(i:int)->int:return i-1

func build():
	var hull=hull_scene().instantiate();add_child(hull)
	var canvas=CANVAS.instantiate()
	for i in cut_plan.size():
		var cut:int=cut_plan[i]
		var pivot=Node3D.new();add_child(pivot);pivot.position=pivot_plan[i];yards.append(pivot)
		var mount=Node3D.new();pivot.add_child(mount);mount.scale=sail_size[i]
		var spar=hull.find_child(SPARS[cut],true,false).duplicate()
		mount.add_child(spar);spar.position=OFFSET[cut]
		var panel:MeshInstance3D=canvas.find_child(PANELS[cut],true,false).duplicate()
		mount.add_child(panel);panel.position=OFFSET[cut];panel.extra_cull_margin=10.
		var surfaces:Array=[]
		for j in panel.mesh.get_surface_count():
			var source=panel.mesh.surface_get_material(j)
			var mat=ShaderMaterial.new();mat.shader=CLOTH
			mat.set_shader_parameter("cut",cut);mat.set_shader_parameter("linen",cloth_texture(i,source))
			mat.set_shader_parameter("dye",source.albedo_color);mat.set_shader_parameter("cloth",source.resource_name.ends_with("linen"))
			panel.set_surface_override_material(j,mat);surfaces.append(mat)
		cloth.append(surfaces)
	for name in SPARS:hull.find_child(name,true,false).free()
	canvas.free()
	anchor=hull.find_child("BowerAnchor",true,false);rudder=hull.find_child("RudderAndTiller",true,false);staff=hull.find_child("Helm_staff",true,false)
	var card:Node3D=hull.find_child("CompassCard",true,false)
	compass=Node3D.new();add_child(compass);compass.position=fitting(Vector3(.82,5.277,8.48))
	card.reparent(compass,false);card.position=-compass.position
	for side in [-1.,1.]:
		var hinge=Node3D.new();add_child(hinge);hinge.position=fitting(Vector3(side*.925,2.35,-2.34))
		var cover=hull.find_child("PortCover" if side<0 else "StarboardCover",true,false)
		cover.reparent(hinge,false);cover.position=-hinge.position;cover.layers=3;covers.append(hinge)
	var hemp=StandardMaterial3D.new();hemp.albedo_color=Color("#bba080");hemp.roughness=.92
	hemp.albedo_texture=preload("res://art/sloop/sloop_structure_hemp_lay.jpg");hemp.uv1_scale=Vector3(1.,15.,1.)
	var mesh=CylinderMesh.new();mesh.height=1.;mesh.top_radius=.017;mesh.bottom_radius=.017
	mesh.rings=0;mesh.radial_segments=8;mesh.material=hemp
	for j in (cut_plan.size()*6+1):
		var rope=MeshInstance3D.new();rope.mesh=mesh;add_child(rope);ropes.append(rope)
	for p in [Vector3(-1.56,3.82,6.03),Vector3(1.56,3.82,9.85)]:
		var lamp=OmniLight3D.new();lamp.light_color=Color("#ffcf89");lamp.light_energy=.91;lamp.omni_range=3.71;lamp.position=fitting(p);add_child(lamp)
	span(ropes.size()-1,fitting(CAT+Vector3.UP*.29),fitting(CAT))
	animate(1.,.42,1.,.48,0.,0.)

func span(i:int,a:Vector3,b:Vector3):
	var d=b-a
	var up=d.normalized()
	var crossbar=up.cross(Vector3.FORWARD if absf(up.z)<.9 else Vector3.RIGHT).normalized()
	ropes[i].transform=Transform3D(Basis(crossbar,d,crossbar.cross(up)),(a+b)*.5)

func local_on_yard(i:int,v:Vector3)->Vector3:
	return yards[i].transform*(sail_size[i]*(v+OFFSET[cut_plan[i]]))

func animate(dt:float,trim:float,wind:float,hoist:float,time:float,helm:float):
	var side=signf(wind);var angle=absf(wind);var luff=1.-smoothstep(.27,1.14,angle)
	var brace=-side*clampf((PI-angle)*.57+.17-trim*.24,0.,1.05)
	var mizzen=-side*minf(angle*.86,.065+trim*1.29)
	for i in yards.size():
		var cut:int=cut_plan[i]
		var setting=clampf(hoist*1.28,0.,1.)
		if cut==1:setting=smoothstep(.24,.97,hoist)
		elif cut==2:setting=hoist
		elif i==5:setting=smoothstep(.39,.99,hoist)
		var target=mizzen if cut==2 else brace*(.94 if cut==1 else (.62 if i==5 else 1.))
		yards[i].rotation.y=lerp_angle(yards[i].rotation.y,target,1.-exp(-3.1*dt))
		if cut==1:yards[i].position.y=pivot_plan[i].y-3.33*(1.-setting)
		for mat in cloth[i]:
			mat.set_shader_parameter("hoist",setting);mat.set_shader_parameter("luff",luff)
			mat.set_shader_parameter("pressure",-side*(1.-luff*.82) if cut==2 else clampf((angle-.37)/1.08,-.32,1.))
			mat.set_shader_parameter("clock",fposmod(time,3600.))
		if cut==2:
			var head=Vector3(0,13.39,7.2);var clew=local_on_yard(i,Vector3(-.046,lerpf(.02,.56,.055+.945*setting),lerpf(-1.25,3.46,.055+.945*setting)))
			for j in 2:
				var s=-1. if j==0 else 1.
				span(6*i+j,local_on_yard(i,Vector3(-.099,5.12,2.85)),head+Vector3(s*.04,0,0))
				span(6*i+2+j,head+Vector3(s*.04,0,0),fitting(Vector3(s*2.68,4.86,8.46)))
				span(6*i+4+j,clew,fitting(Vector3(s*.61,4.81,11.59)))
			continue
		var half=4.72 if cut==0 else 3.16
		var drop=.042+.958*setting
		for j in 2:
			var s=-1. if j==0 else 1.
			var tip=local_on_yard(i,Vector3(s*half*.955,-.069,0))
			var head=pivot_plan[i]+Vector3(0,1.12 if cut==0 else .78,.16)
			if i==5:head=Vector3(0,5.31,-15.60)
			span(6*i+j,tip,head)
			var end=Vector3(s*(2.91 if i<2 else 3.02),3.01,-2.04 if i<2 else 3.87)
			if i==5:end=Vector3(s*1.51,3.07,-10.62)
			span(6*i+2+j,tip,fitting(end))
			var x=lerpf(4.51 if cut==0 else 2.97,5.02 if cut==0 else 3.66,drop)
			var clew=local_on_yard(i,Vector3(s*x,lerpf(-.18,-5.76 if cut==0 else -3.38,drop),.34*drop-.066))
			var lead=local_on_yard(sheet_yard(i),Vector3(s*(2.83 if i>=6 else 4.45),-.067,0)) if cut==1 else fitting(end+Vector3(0,-.22,-.71))
			span(6*i+4+j,clew,lead)
	helm_angle=lerp_angle(helm_angle,clampf(helm,-1.,1.)*.49,1.-exp(-dt*4.2))
	rudder.rotation.y=helm_angle;staff.rotation.z=helm_angle*.85;compass.rotation.y=-get_parent().rotation.y
	hatch_angle=move_toward(hatch_angle,hatch_target,dt*2.4)
	covers[0].rotation.z=hatch_angle;covers[1].rotation.z=-hatch_angle

func ground_tackle(dt:float,anchored:bool,atlas):
	if anchored and not paid_out:
		ground_point=to_global(fitting(CAT));ground_point.y=minf(ground_point.y,atlas.height_at(Vector2(ground_point.x,ground_point.z))+1.52)
	paid_out=anchored
	anchor.position=anchor.position.move_toward(to_local(ground_point) if anchored else fitting(CAT),dt*1.92)
	span(ropes.size()-1,fitting(CAT+Vector3.UP*.29),anchor.position)

static func beam(z:float)->float:
	for i in range(1,Z.size()):
		if z<=Z[i]:return lerpf(W[i-1],W[i],inverse_lerp(Z[i-1],Z[i],z))
	return W[-1]

func deck_y(z:float,x:float)->float:
	var y=2.15+.34*pow(maxf(-z,0.)/12.,3)+.10*pow(maxf(z,0.)/12.,2)-.008*x*x
	if in_cabin:return y
	if z>=5.:return y+2.23
	if absf(absf(x)-2.62)<.51:return y+2.23*clampf((z-2.30)/2.7,0.,1.)
	return y

func obstructed(p:Vector2)->bool:
	if in_cabin and p.y>5.:
		return (p.y>11.36 or absf(p.x)>beam(p.y)-.47 or (p.y>9.95 and p.y<11.27 and absf(p.x)<1.52)
			or (p.y>7.02 and p.y<10.05 and absf(p.x)>1.13))
	if p.y>=5.:
		return p.distance_to(Vector2(0,7.2))<.40 or Rect2(.36,8.03,1.03,.90).has_point(p) or p.distance_to(Vector2(0,8.96))<.22
	return (p.distance_to(Vector2(0,-6))<.40 or p.distance_to(Vector2(0,.66))<.44
		or Rect2(-1.20,-4.04,2.40,3.40).has_point(p) or Rect2(-1.73,-8.08,3.46,.83).has_point(p))

func restore_footing(p:Vector2)->Vector2:
	p.y=clampf(p.y,-10.73,11.32);p.x=clampf(p.x,-beam(p.y)+.35,beam(p.y)-.35)
	if not obstructed(p):return p
	for k in range(1,30):
		for sign_x in [-1.,1.]:
			var q=p+Vector2(sign_x*k*.115,0)
			if absf(q.x)<beam(q.y)-.40 and not obstructed(q):return q
	return Vector2(0,6.10 if in_cabin else 8.16)

func deck_step(point:Vector2,delta:Vector2,_cargo:Node3D)->Vector2:
	var p=point
	for step in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		var q=p+step;q.y=clampf(q.y,-10.73,11.32);q.x=clampf(q.x,-beam(q.y)+.35,beam(q.y)-.35)
		var cabin=in_cabin
		var on_steps=absf(absf(q.x)-2.62)<.44
		if q.y>2.38 and q.y<4.98 and step.x!=0. and (absf(absf(p.x)-2.62)<.44)!=on_steps:continue
		if p.y<5. and q.y>=5.:
			if absf(q.x)<.42:in_cabin=true
			elif not on_steps:continue
		elif p.y>=5. and q.y<5.:
			if (in_cabin and absf(q.x)>=.42) or (not in_cabin and not on_steps):continue
			in_cabin=false
		if not obstructed(q):p=q
		else:in_cabin=cabin
	return p
