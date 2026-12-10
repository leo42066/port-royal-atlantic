extends Node3D
# Closed leather gloves. Each grip and its cuffed sleeve is a single cached surface.
static var models:={}
const HIDE=Color("#71432b")
const SEAM=Color("#ad7946")
const COAT=Color("#25354a")
var left:MeshInstance3D
var right:MeshInstance3D
var port:MeshInstance3D
var starboard:MeshInstance3D

static func tube(st:SurfaceTool,points:Array,radii:Array,tint:Color,flat:=1.):
	var last:=[]
	var axis:=Vector3.RIGHT
	for i in points.size():
		var along:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		if absf(along.dot(axis))>.96:axis=Vector3.UP if absf(along.y)<.9 else Vector3.BACK
		axis=axis.slide(along).normalized()
		var cross:=along.cross(axis)
		var ring:=[]
		for j in 12:
			var a:=TAU*j/12.
			ring.append(points[i]+(cos(a)*axis+sin(a)*cross*flat)*radii[i])
		if i:
			for j in 12:
				for point in [last[j-1],ring[j-1],ring[j],last[j-1],ring[j],last[j]]:
					st.set_color(tint);st.add_vertex(point)
		last=ring

static func make(which:String)->Mesh:
	if models.has(which):return models[which]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if which=="sleeve":
		var shape:=[0.,.014,.019,.065,.075,.083,.092,.14,.17,.18,.27,.32,.35,.46]
		var path:=[]
		for z in shape:path.append(Vector3.BACK*z)
		tube(st,path,[.035,.05,.054,.054,.055,.053,.049,.058,.061,.059,.066,.069,.066,.075],COAT)
		for z in [.021,.067]:tube(st,[Vector3.BACK*z,Vector3.BACK*(z+.003)],[.055,.0555],SEAM)
	else:
		# In grip space the handle runs on local Y. The thumb opposes the fingertips.
		var compact:=which=="crank"
		var r:=.010 if compact else .016
		var x:=-r-.017
		tube(st,[Vector3(x-.052,-.02,-.051),Vector3(x-.03,-.01,-.028),Vector3(x-.009,0,-.011),Vector3(x,.002,.008),Vector3(x+.006,.002,.024),Vector3(x+.012,0,.028)],[.028,.035,.042,.041,.036,.001],HIDE)
		for i in 4:
			var y:=(1.5-i)*.019
			var d:=r+.009
			var tip:=.009 if i<3 else .007
			var arch:=[Vector3(x,y,.003),Vector3(x+.003,y,d*.74),Vector3(-.012,y,d),Vector3(.006,y,d),Vector3(d*.88,y,d*.55),Vector3(d,y,-.004),Vector3(d*.82,y,-d*.58),Vector3(.009,y,-d*.88),Vector3(.004,y,-d*.86)]
			tube(st,arch,[.010,.011,.011,.010,.010,tip,tip,tip*.8,.001],HIDE.lightened(.018*i))
			var seam:=[]
			for pt in arch.slice(1,6):seam.append(pt+Vector3(pt.x,0,pt.z).normalized()*.010)
			tube(st,seam,[.0005,.0007,.0006,.0006,.0005],SEAM)
		tube(st,[Vector3(x-.018,.01,-.021),Vector3(x,.022,-.024),Vector3(-.009,.035,-.023),Vector3(.012,.041,-.013),Vector3(.017,.041,.001),Vector3(.016,.039,.008)],[.015,.016,.014,.013,.010,.001],HIDE.lightened(.05))
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true
	mat.roughness=.83;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.index();st.generate_normals();st.set_material(mat);models[which]=st.commit()
	return models[which]

func piece(which:String)->MeshInstance3D:
	var obj:=MeshInstance3D.new();obj.mesh=make(which)
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(obj)
	return obj

func _ready():
	left=piece("grip");right=piece("crank")
	port=piece("sleeve");starboard=piece("sleeve")

func arm(sleeve:MeshInstance3D,hand:MeshInstance3D,elbow:Vector3):
	var wrist:=hand.to_global(Vector3(-.063,-.012,-.036))
	var dir:=elbow-wrist
	sleeve.global_transform=Transform3D(Basis.looking_at(-dir.normalized(),Vector3.UP).scaled_local(Vector3(1.,1.,dir.length()/.46)),wrist)

func pose(eye:Node3D,pole:Node3D,grip:Vector3,knob:Vector3):
	left.global_transform=Transform3D(pole.global_basis*Basis(Vector3.UP,.53),grip)
	right.global_transform=Transform3D(pole.global_basis*Basis(Vector3.BACK,PI*.5)*Basis(Vector3.UP,-1.28),knob+pole.global_basis.x*.015)
	arm(port,left,eye.to_global(Vector3(-.36,-.47,-.12)))
	arm(starboard,right,eye.to_global(Vector3(.46,-.49,-.12)))
