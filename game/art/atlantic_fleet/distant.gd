extends Node3D
const PLANS=preload("res://art/atlantic_fleet/ships.json")
var yards:Array[Node3D]=[]
var cloth:Array[Node3D]=[]
var cuts:Array=[]
var heights:Array=[]
var pennant:MeshInstance3D
func panel(width:float,height:float,lateen:bool,material:Material)->ArrayMesh:
	var mesh=SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES);mesh.set_material(material)
	for row in 6:
		for col in 12:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var u=(col+corner.x)/12.;var v=(row+corner.y)/6.
				var p=Vector3((u-.5)*width*(1.+.12*v),-v*height+.20*sin(PI*u)*v,-.16-.65*sin(PI*v)*sin(PI*u))
				if lateen:p=Vector3(-.11-.32*sin(PI*v)*sin(PI*u),lerpf(height,.08,v),lerpf(width*.72,lerpf(-width*.27,width,u),v))
				mesh.set_uv(Vector2(u,1.-v));mesh.add_vertex(p)
	mesh.generate_normals();mesh.index();return mesh.commit()
func build(kind:String):
	var spec=PLANS.data[kind];scale=Vector3(spec.unit[0],spec.unit[1],spec.unit[2])
	add_child(load("res://art/atlantic_fleet/"+kind+"_distant.glb").instantiate())
	var linen=StandardMaterial3D.new();linen.cull_mode=BaseMaterial3D.CULL_DISABLED;linen.roughness=.94
	linen.albedo_texture=preload("res://art/ketch/ketch_canvas_MainCourse.jpg")
	var points=[Vector3(0,12.55,-6),Vector3(0,18.05,-6.205),Vector3(0,14.41,.66),Vector3(0,20.97,.455),Vector3(0,5.58,7.2),Vector3(0,4.73,-14.54)]
	var dims=[Vector2(11.4,7.9),Vector2(7.52,5.21),Vector2(13.43,9.41),Vector2(8.56,6.26),Vector2(5.10,7.24),Vector2(5.14,2.55)]
	cuts=[0,1,0,1,2,0]
	if kind!="fluyt":points.append(Vector3(0,24.68,.24));dims.append(Vector2(5.3,3.45));cuts.append(1)
	if kind=="escort":points.append(Vector3(0,21.76,-6.41));dims.append(Vector2(4.5,3.35));cuts.append(1)
	var oak=StandardMaterial3D.new();oak.albedo_color=Color("#857158")
	for i in points.size():
		var pivot=Node3D.new();add_child(pivot);pivot.position=points[i];yards.append(pivot);heights.append(pivot.position.y)
		var fabric=MeshInstance3D.new();var mat=linen
		if kind=="galleon" and i==2:mat=linen.duplicate();mat.albedo_texture=preload("res://art/atlantic_fleet/burgundy_course.jpg")
		var w=dims[i].x*(.87 if kind=="fluyt" and i<4 else 1.);fabric.mesh=panel(w,dims[i].y,cuts[i]==2,mat)
		pivot.add_child(fabric);cloth.append(fabric)
		if cuts[i]!=2:
			var spar=MeshInstance3D.new();var stick=CylinderMesh.new();stick.height=w*1.04;stick.radial_segments=6;stick.rings=0;stick.top_radius=.074;stick.bottom_radius=.074;stick.material=oak;spar.mesh=stick
			pivot.add_child(spar);spar.rotation.z=PI*.5
		else:
			var lo=Vector3(0,-.12,-1.43)*Vector3(1.,1.45,1.48);var hi=Vector3(0,5.30,2.99)*Vector3(1.,1.45,1.48)
			spar_between(pivot,lo,hi,oak,.073)
		if i>=6:
			var lower:int=3 if i==6 else 1
			spar_between(self,points[lower]+Vector3.UP*.02,points[i]+Vector3.UP*.97,oak,.063)
	pennant=preload("res://art/atlantic_fleet/ensign.gd").new();add_child(pennant)
	pennant.setup(kind,Vector3(0,22.24,.45) if kind=="fluyt" else Vector3(0,25.62,.24))
func spar_between(parent:Node3D,a:Vector3,b:Vector3,wood:Material,radius:float):
	var spar=MeshInstance3D.new();var stick=CylinderMesh.new()
	stick.height=a.distance_to(b);stick.radial_segments=7;stick.rings=0;stick.top_radius=radius*.59;stick.bottom_radius=radius;stick.material=wood
	spar.mesh=stick;parent.add_child(spar);spar.position=(a+b)*.5;spar.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
func animate(dt:float,trim:float,wind:float,hoist:float,_time:float):
	pennant.fly(wind,_time)
	var brace=-signf(wind)*clampf((PI-absf(wind))*.57+.17-trim*.24,0.,1.05)
	for i in yards.size():
		var setting=smoothstep(.24,.97,hoist) if cuts[i]==1 else hoist
		yards[i].rotation.y=lerp_angle(yards[i].rotation.y,(-signf(wind)*minf(absf(wind)*.86,.065+trim*1.29)) if cuts[i]==2 else brace,1.-exp(-3.1*dt))
		if cuts[i]==1:yards[i].position.y=heights[i]-2.83*(1.-setting)
		cloth[i].scale=Vector3(1.,maxf(.08,setting),1.) if cuts[i]!=2 else Vector3(1.,1.,maxf(.08,setting))
