extends RefCounted

var surfaces={}
var materials={}
var parent=Node3D.new()
func material(key:String,tint:Color,texture=null):
	var m=StandardMaterial3D.new();m.albedo_color=tint;m.roughness=.79;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if texture:m.albedo_texture=texture
	materials[key]=m
func tri(key:String,a:Vector3,b:Vector3,c:Vector3):
	if not surfaces.has(key):
		var g=SurfaceTool.new();g.begin(Mesh.PRIMITIVE_TRIANGLES);g.set_material(materials[key]);surfaces[key]=g
	var s:SurfaceTool=surfaces[key];var n=(b-a).cross(c-a).normalized()
	for p in [a,c,b]:
		s.set_normal(n);s.set_uv(Vector2(p.x+p.z,-p.y+p.z)*3.6);s.add_vertex(p)
func quad(k,a,b,c,d):
	tri(k,a,b,c);tri(k,a,c,d)
func bar(k:String,a:Vector3,b:Vector3,width:float):
	var axis=(b-a).normalized();var u=axis.cross(Vector3.FORWARD if absf(axis.z)<.85 else Vector3.UP).normalized()*width*.5
	var v=axis.cross(u);var ring=[u+v,-u+v,-u-v,u-v]
	for j in 4:quad(k,a+ring[j],a+ring[(j+1)%4],b+ring[(j+1)%4],b+ring[j])
func box(k:String,center:Vector3,size:Vector3):
	var a=[]
	for y in [-.5,.5]:
		for p in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
			a.append(center+Vector3(p.x*size.x,y*size.y,p.y*size.z))
	for f in [[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]]:
		quad(k,a[f[0]],a[f[1]],a[f[2]],a[f[3]])
func create(kind:String)->Node3D:
	material("timber",Color("#ad8964"),preload("res://assets/wood.jpg"))
	material("metal",Color("#4c463a"));material("calamus",Color("#b59265"));material("feather",Color("#e1d3b9"));material("barb",Color("#bcad95"))
	material("hide",Color("#684836"));material("paper",Color("#d6c197"));material("ink",Color("#635342"));material("hemp",Color("#ab9566"))
	if kind=="ledger":
		bar("metal",Vector3.ZERO,Vector3(0,.014,0),.0024);bar("calamus",Vector3.UP*.013,Vector3(.007,.20,0),.0038)
		for i in 18:
			var u=(i+.2)/19.;var y=.077+u*.146;var r=.0135*sin(u*PI)
			for side in [-1,1]:
				var a=Vector3(.005,y,0);var b=a+Vector3(side*r,.016,-.002);var c=a+Vector3(.001,.013,0)
				tri("barb" if i%5==0 else "feather",a,b,c)
	elif kind=="book":
		box("hide",Vector3(0,.005,0),Vector3(.32,.012,.211))
		for side in [-1,1]:
			for j in 5:
				var inner=Vector3(side*.003,.012+j*.001,0);var mid=Vector3(side*.061,.023+j*.001,0);var edge=Vector3(side*.153,.014+j*.001,0)
				for pts in [[inner,mid],[mid,edge]]:
					quad("paper",pts[0]+Vector3.FORWARD*.098,pts[0]+Vector3.BACK*.098,pts[1]+Vector3.BACK*.098,pts[1]+Vector3.FORWARD*.098)
			for row in 12:
				var z=-.080+row*.013;var w=.075+.027*absf(sin(row*12.2))
				bar("ink",Vector3(side*.033,.026,z),Vector3(side*(.033+w),.020,z),.0009)
	elif kind=="carry":
		for j in 4:
			var y=-.106+j*.070
			for s in [-1,1]:
				box("timber",Vector3(0,y,s*.168),Vector3(.431,.066,.015));box("timber",Vector3(s*.209,y,0),Vector3(.015,.066,.334))
		for side in [-1,1]:
			for z in [-.151,.151]:box("timber",Vector3(side*.201,0,z),Vector3(.040,.295,.038))
		for j in 5:box("timber",Vector3(j*.087-.174,.139,0),Vector3(.085,.016,.346))
	else:
		for j in 6:
			for k in 28:
				var a=k*TAU/28.;var b=(k+1)*TAU/28.;var radius=.059+j*.0032
				bar("hemp",Vector3(cos(a)*radius,sin(a)*radius,j*.006),Vector3(cos(b)*radius,sin(b)*radius,j*.006),.006)
	var mesh=ArrayMesh.new()
	for surf in surfaces.values():surf.index();surf.commit(mesh)
	var mi=MeshInstance3D.new();mi.mesh=mesh;mi.visibility_range_end=38.;parent.add_child(mi);return parent
