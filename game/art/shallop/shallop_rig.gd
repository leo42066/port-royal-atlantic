extends Node3D

const HULL="res://art/shallop/shallop_hull.glb"
const SAILS="res://art/shallop/shallop_sails.glb"
const WORKING_CANVAS=preload("res://art/shallop/sprit_canvas.gdshader")
const MAST_Z=-1.04
const BENCH_Z=[-2.38,-1.04,.82,2.19]
const CARGO_Z=[-1.73,-.51,.36,1.49]
const STAY_HEAD=Vector3(0,6.058,MAST_Z)
const SPRIT_HEEL=Vector3(0,1.30,.117)
var sheet_pivot:=Node3D.new()
var sprit:Node3D
var rudder:Node3D
var sheets:Array[MeshInstance3D]=[]
var cloth:Array[ShaderMaterial]=[]
var trim_angle:=0.
var helm_angle:=0.

func build():
	var hull:=preload("res://art/fleet_detail.gd").scene(self,HULL).instantiate()
	add_child(hull)
	add_child(sheet_pivot)
	sheet_pivot.position=Vector3(0,1.50,MAST_Z)
	sheet_pivot.scale.y=.75
	sprit=hull.find_child("DiagonalSprit",true,false)
	sprit.reparent(sheet_pivot,false)
	sprit.position=SPRIT_HEEL
	rudder=hull.find_child("RudderAndTiller",true,false)
	var canvas:=preload("res://art/fleet_detail.gd").scene(self,SAILS).instantiate()
	add_child(canvas)
	for name_on_plan in ["SpritMain","Staysail"]:
		var panel:MeshInstance3D=canvas.find_child(name_on_plan,true,false)
		if name_on_plan=="SpritMain":panel.reparent(sheet_pivot,false)
		else:
			var peak:=Vector3(0,5.991,-1.086)
			panel.scale=Vector3(1.,.75,.75)
			panel.position+=peak*(Vector3.ONE-panel.scale)
		panel.extra_cull_margin=5.
		for surface in panel.mesh.get_surface_count():
			var src=panel.mesh.surface_get_material(surface)
			var material:=ShaderMaterial.new()
			material.shader=WORKING_CANVAS
			material.set_shader_parameter("weave",src.albedo_texture)
			material.set_shader_parameter("dye",src.albedo_color)
			material.set_shader_parameter("cloth",src.resource_name.ends_with("canvas"))
			material.set_shader_parameter("staysail",name_on_plan=="Staysail")
			panel.set_surface_override_material(surface,material)
			cloth.append(material)
	var line_mat:=StandardMaterial3D.new()
	line_mat.albedo_color=Color("#bc9f79")
	line_mat.roughness=.85
	line_mat.albedo_texture=preload("res://art/sloop/sloop_structure_hemp_lay.jpg")
	line_mat.uv1_scale=Vector3(1.,13.,1.)
	var braid:=CylinderMesh.new()
	braid.height=1.;braid.top_radius=.009;braid.bottom_radius=.009
	braid.radial_segments=10;braid.rings=0;braid.material=line_mat
	for i in 8:
		var line:=MeshInstance3D.new()
		line.mesh=braid
		add_child(line)
		sheets.append(line)
	animate(1.,.42,1.,.48,0.,0.)

func lead(i:int,a:Vector3,b:Vector3):
	var diff=b-a
	var up=diff.normalized()
	var side=up.cross(Vector3.RIGHT if absf(up.x)<.9 else Vector3.FORWARD).normalized()
	sheets[i].transform=Transform3D(Basis(side,diff,side.cross(up)),(a+b)*.5)

func animate(dt:float,trim:float,wind:float,hoist:float,t:float,helm:float):
	var side=signf(wind)
	var spread=minf(absf(wind)*.89,.075+trim*1.32)
	trim_angle=lerp_angle(trim_angle,-side*spread,1.-exp(-dt*3.4))
	sheet_pivot.rotation.y=trim_angle
	sprit.rotation.x=lerpf(.048,.440,hoist)
	var luff=1.-smoothstep(.22,1.08,absf(wind))
	var jib_side=sin(trim_angle)*.56*hoist
	for mat in cloth:
		mat.set_shader_parameter("hoist",hoist)
		mat.set_shader_parameter("pressure",-side*(1.-.79*luff))
		mat.set_shader_parameter("flutter",luff)
		mat.set_shader_parameter("sheet_side",jib_side)
		mat.set_shader_parameter("clock",fposmod(t,3600.))
	var clew=sheet_pivot.transform*Vector3(0,1.60+1.09*(1.-hoist),lerpf(.16,4.04,hoist))
	var horse=Vector3(sin(trim_angle)*.54,.815,2.69)
	lead(0,Vector3(-.717,1.091,2.69),horse)
	lead(1,horse,Vector3(.717,1.091,2.69))
	lead(2,horse,clew)
	lead(3,clew+Vector3(.016,.019,0),Vector3(.657,1.02,2.77))
	var jib_clew=Vector3(jib_side,1.687,-1.410)
	var jib_peak:=Vector3(0,5.991,-1.086)
	jib_clew=jib_peak+(jib_clew-jib_peak)*Vector3(1.,.75,.75)
	lead(4,jib_clew,Vector3(-1.141,.880,-.36))
	lead(5,jib_clew,Vector3(1.141,.880,-.36))
	var jib_head=Vector3(0,1.325,-3.867).lerp(Vector3(0,5.991,-1.086),lerpf(.024,1.,hoist))
	jib_head=jib_peak+(jib_head-jib_peak)*Vector3(1.,.75,.75)
	lead(6,jib_head,STAY_HEAD)
	lead(7,STAY_HEAD+Vector3.LEFT*.022,Vector3(-1.139,.896,-.59))
	helm_angle=lerp_angle(helm_angle,clampf(helm,-1.,1.)*.49,1.-exp(-dt*4.2))
	rudder.quaternion=Quaternion(Vector3(0,1.,.122).normalized(),helm_angle)

static func sole(z:float)->float:
	return .172+.075*pow(absf(z)/4.,2.5)

static func footing(p:Vector2)->float:
	var y=sole(p.y)-.014*p.x*p.x
	# Ease the eye over low thwarts as the sailor steps across them.
	for z in BENCH_Z:
		var up=1.-smoothstep(.14,.42,absf(z-p.y))
		y=maxf(y,lerpf(sole(p.y),.66+.044*pow(absf(z)/3.,2.),up))
	if absf(p.y)>2.79:
		y=lerpf(y,.78+.25*(absf(p.y)-3.),smoothstep(2.79,3.06,absf(p.y)))
	return y

static func cargo_place(i:int)->Vector3:
	var z:float=CARGO_Z[i/2]
	var offset=.483 if i<2 else .553
	var x=offset if i%2 else -offset
	return Vector3(x,sole(z)-.014*x*x,z)

func deck_step(start:Vector2,delta:Vector2,freight:Node3D)->Vector2:
	var result=start
	for axis in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		var q:Vector2=result+axis
		q.y=clampf(q.y,-3.27,3.26)
		var t=q.y/4.
		var width=.009+1.291*pow(1.-t*t,.98)*(1.+.035*t)
		q.x=clampf(q.x,-maxf(.03,width*.84-.16),maxf(.03,width*.84-.16))
		if q.distance_to(Vector2(0,MAST_Z))<.245:continue
		var blocked=false
		for pack in freight.get_children():
			var d=q-Vector2(pack.position.x,pack.position.z)
			if absf(d.x)<.37 and absf(d.y)<.38:
				blocked=true;break
		if not blocked:result=q
	return result
