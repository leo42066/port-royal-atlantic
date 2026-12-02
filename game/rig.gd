extends Node3D

var spar:=Node3D.new()
var main:=MeshInstance3D.new()
var jib:=MeshInstance3D.new()
var textile:=ShaderMaterial.new()
var sheet:MeshInstance3D
var cargo:=Node3D.new()
var extra_lot:=Node3D.new()
var sail_angle:=0.0

func line_mesh(radius:float, material:Material)->MeshInstance3D:
	var mesh:=CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.height=1;mesh.radial_segments=8;mesh.rings=0;mesh.material=material
	var mi:=MeshInstance3D.new();mi.mesh=mesh;return mi

func span(mi:MeshInstance3D,a:Vector3,b:Vector3):
	var y:=(b-a).normalized()
	var x:=y.cross(Vector3.RIGHT if absf(y.x)<.9 else Vector3.FORWARD).normalized()
	mi.transform=Transform3D(Basis(x,y*a.distance_to(b),x.cross(y)),(a+b)*.5)

func sail_mesh(a:Vector3,b:Vector3,c:Vector3,d:Vector3)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		for j in 16:
			for p in [Vector2(i,j),Vector2(i+1,j),Vector2(i,j+1),Vector2(i+1,j),Vector2(i+1,j+1),Vector2(i,j+1)]:
				var uv:=Vector2(p.x/18.,p.y/16.)
				var xyz:=a.lerp(b,uv.x).lerp(c.lerp(d,uv.x),uv.y)
				st.set_uv(uv);st.set_normal(Vector3.RIGHT);st.add_vertex(xyz)
	return st.commit()

func ready_rig():
	textile.shader=preload("res://shaders/canvas.gdshader")
	textile.set_shader_parameter("canvas_map",preload("res://assets/sailcloth.jpg"))
	add_child(spar);spar.position=Vector3(0,3.35,-1.28)
	main.mesh=sail_mesh(Vector3(0,0,0),Vector3(0,.19,5.35),Vector3(0,5.4,0),Vector3(0,7.04,2.2))
	main.material_override=textile;spar.add_child(main)
	jib.mesh=sail_mesh(Vector3(0,1.92,-7.02),Vector3(0,2.75,-2.2),Vector3(0,9.85,-1.43),Vector3(0,9.84,-1.42))
	jib.material_override=textile;add_child(jib)
	var varnish:=StandardMaterial3D.new();varnish.albedo_texture=preload("res://assets/wood.jpg");varnish.albedo_color=Color("#c8a47e")
	for ends in [[Vector3(0,-.045,-.1),Vector3(0,.14,5.49)],[Vector3(0,5.41,-.09),Vector3(0,7.12,2.3)]]:
		var pole:=line_mesh(.067,varnish);spar.add_child(pole);span(pole,ends[0],ends[1])
	var rope:=StandardMaterial3D.new();rope.albedo_color=Color("#877b64");rope.albedo_texture=preload("res://assets/wood.jpg")
	sheet=line_mesh(.026,rope);add_child(sheet)
	var pulley:=MeshInstance3D.new();var block:=SphereMesh.new();block.radius=.10;block.height=.28;block.material=varnish;pulley.mesh=block;spar.add_child(pulley);pulley.position=Vector3(0,-.02,4.64)
	add_child(cargo)
	var plank:=BoxMesh.new();plank.size=Vector3(.15,.10,2.45);plank.material=varnish
	for i in 20:
		var mi:=MeshInstance3D.new();mi.mesh=plank;mi.position=Vector3(.8+(i%4)*.155,1.12+floorf(i/4.)*.104,-.86);cargo.add_child(mi)
	for z in [-1.67,-.10]:
		var strap:=line_mesh(.026,rope);cargo.add_child(strap);span(strap,Vector3(.72,1.60,z),Vector3(1.37,1.60,z))
	cargo.add_child(extra_lot)
	for i in 16:
		var mi:=MeshInstance3D.new();mi.mesh=plank;mi.position=Vector3(-1.30+(i%4)*.155,1.12+floorf(i/4.)*.104,.54);extra_lot.add_child(mi)
	for z in [-.15,1.28]:
		var strap:=line_mesh(.025,rope);extra_lot.add_child(strap);span(strap,Vector3(-1.39,1.51,z),Vector3(-.76,1.51,z))

func update_rig(dt:float,trim:float,wind_angle:float,hoist:float,luff:float,t:float,loaded:bool,heavy:bool):
	var reach:=maxf(.05,minf(absf(wind_angle)*.88,.08+trim*1.39))
	sail_angle=lerp_angle(sail_angle,signf(wind_angle)*reach,1-exp(-3.1*dt))
	spar.rotation.y=-sail_angle
	spar.scale.y=maxf(.044,hoist)
	jib.scale.y=maxf(.22,hoist);jib.position.y=1.88*(1-jib.scale.y)
	textile.set_shader_parameter("clock",t);textile.set_shader_parameter("luff",luff);textile.set_shader_parameter("side",-signf(wind_angle))
	span(sheet,spar.transform*Vector3(0,-.065,4.64),Vector3(.84,1.53,3.05))
	cargo.visible=loaded;extra_lot.visible=heavy
