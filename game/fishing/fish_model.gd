extends Node3D
const Catalog=preload("res://fishing/catalog.gd")
const FishSkin=preload("res://fishing/fish_skin.gdshader")
var skin:=ShaderMaterial.new()
var fins:StandardMaterial3D
var tail:MeshInstance3D
var species:=""
var profile:=""
var belly:=.13
var girth:=.075

func pigment(color:Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color;m.roughness=.35;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func sphere(pos:Vector3,extent:Vector3,m:Material):
	var node:=MeshInstance3D.new()
	var mesh:=SphereMesh.new();mesh.radius=.5;mesh.height=1.;mesh.radial_segments=12;mesh.rings=6
	node.mesh=mesh;node.position=pos;node.scale=extent;node.material_override=m;add_child(node)

func fin(points:Array,mat:Material) -> MeshInstance3D:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Vector3.ZERO
	for p:Vector3 in points: center+=p
	center/=points.size()
	center.z+=.006
	for i in points.size():
		for p:Vector3 in [center,points[i],points[(i+1)%points.size()]]:st.add_vertex(p)
	st.generate_normals()
	var node:=MeshInstance3D.new();node.mesh=st.commit();node.material_override=mat;add_child(node)
	return node

func configure(name_of_fish:String,cm:float):
	if species==name_of_fish:
		scale=Vector3.ONE*cm*.01
		return
	for n in get_children():n.free()
	species=name_of_fish
	var row:Array=Catalog.SPECIES[species]
	profile=row[6];belly=.13;girth=.075
	match profile:
		"halfbeak": belly=.065;girth=.049
		"porgy","bass","snapper","jack": belly=.19;girth=.089
		"dolphinfish": belly=.158;girth=.084
	var addition:Dictionary=Catalog.Expansion.data.species.get(species,{})
	var form:Array=[] if addition.is_empty() else preload("res://fishing/plates.gd").form(species)
	if not form.is_empty():belly=form[0];girth=form[1]
	var back:=Color.from_string(row[7],Color.DARK_SLATE_GRAY)
	var side:=Color.from_string(row[8],Color.SILVER)
	skin.shader=FishSkin
	skin.set_shader_parameter("back_color",back);skin.set_shader_parameter("side_color",side)
	skin.set_shader_parameter("pattern",{"mackerel":1,"snapper":2,"dolphinfish":3,"porgy":4,"bass":4}.get(profile,0))
	if not addition.is_empty():
		var patterns:={"bars":1,"vermilion":2,"spots":5,"mottle":5,"fleck":5,"tailspots":5,"upperdots":5,"rose":6,"yellowstripe":7,"band":8,"lateral":8,"dotline":9,"scutes":9,"thumb":10,"tailspot":11}
		skin.set_shader_parameter("pattern",patterns.get(addition.mark,0))
	var positions=[-.41,-.35,-.27,-.13,.04,.17,.27,.34,.40,.44]
	if not form.is_empty():positions[-1]*=float(form[3]);positions[-2]*=lerpf(1.,float(form[3]),.5)
	var radii=[.13,.23,.5,.8,1.,.99,.84,.65,.38,.06]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(positions.size()-1):
		for j in 24:
			for ij in [[i,j],[i+1,j],[i+1,j+1],[i,j],[i+1,j+1],[i,j+1]]:
				var ring:int=ij[0];var theta:float=TAU*ij[1]/24.;var rad:float=radii[ring]
				var y:=sin(theta);var z:=cos(theta)
				var slope:float=(radii[mini(ring+1,radii.size()-1)]-radii[maxi(0,ring-1)])/(positions[mini(ring+1,radii.size()-1)]-positions[maxi(0,ring-1)])
				st.set_normal(Vector3(-slope*girth,y*girth/belly,z).normalized())
				st.set_uv(Vector2(float(positions[ring])+.5,(y+1.)*.5))
				st.add_vertex(Vector3(positions[ring],rad*y*belly+maxf(0.,float(positions[ring]))*.026,rad*z*girth))
	var body:=MeshInstance3D.new();body.mesh=st.commit();body.material_override=skin;add_child(body)
	fins=pigment(side.lerp(back,.66) if profile!="snapper" else Color("#a8705c"))
	tail=fin([Vector3(-.39,.025,0),Vector3(-.53,.145,0),Vector3(-.49,.025,0),Vector3(-.465 if form.is_empty() else -.535+.10*float(form[2]),0,0),Vector3(-.52,-.134,0),Vector3(-.39,-.02,0)],fins)
	var start:=.28 if profile=="dolphinfish" else .12
	if not form.is_empty() and form[5] in ["three","spines","divided","fringe","long","finlets","adipose"]:
		var count:int={"three":3,"spines":10,"divided":5,"fringe":16,"long":4,"finlets":7,"adipose":2}[form[5]]
		for i in count:
			var x:=lerpf(-.29,.13,float(i)/maxi(1,count-1));var y:=belly*(1.-(x+.04)*(x+.04)*4.5)
			fin([Vector3(x-.19/count,y*.77,0),Vector3(x,y+float(form[4])*(.42 if i==0 else .73),0),Vector3(x+.22/count,y*.86,0)],fins)
			if form[5]=="fringe":fin([Vector3(x-.016,-y*.84,0),Vector3(x,-y-.025,0),Vector3(x+.021,-y*.82,0)],fins)
	else:fin([Vector3(start,belly*.82,0),Vector3(start-.028,belly+.082,0),Vector3(-.07,belly+.036,0),Vector3(-.28,belly*.58,0),Vector3(-.12,belly*.7,0)],fins)
	fin([Vector3(-.10,-belly*.8,0),Vector3(-.24,-belly*.99,0),Vector3(-.26,-belly*.48,0)],fins)
	for sign_at in [-1.,1.]:
		var s:float=sign_at
		fin([Vector3(.16,-.006,s*girth*.96),Vector3(.09,-.023,s*girth*1.19),Vector3(-.035,-.066,s*girth*1.65),Vector3(.13,-.043,s*girth)],fins)
		if profile=="flatfish" and s<0.:continue
		sphere(Vector3(.302,.035,s*girth*.72),Vector3(.066,.062,.025),pigment(Color("#aa9e69")))
		sphere(Vector3(.310,.036,s*girth*.85),Vector3(.035,.04,.013),pigment(Color("#101919")))
		fin([Vector3(.205,.067,s*girth*.87),Vector3(.184,.003,s*girth*1.01),Vector3(.208,-.055,s*girth*.90),Vector3(.193,.002,s*girth*1.02)],fins)
	if profile=="flatfish":
		sphere(Vector3(.27,.063,girth*.83),Vector3(.041,.040,.021),pigment(Color("#242825")))
		rotation.x=-1.15
	else:rotation.x=0.
	if profile=="halfbeak":sphere(Vector3(.509,-.007,0),Vector3(.20,.015,.022),pigment(side))
	scale=Vector3.ONE*cm*.01

func swim(phase:float):
	skin.set_shader_parameter("swim",phase)
	if tail:tail.position.z=sin(phase+2.6)*.071;tail.rotation.y=cos(phase+2.6)*.095
