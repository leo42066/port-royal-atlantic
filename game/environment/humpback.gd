extends Node3D
# Metres, forward -Z. Each row describes a cross-section of a continuous loft.
static var meshes:Dictionary={}
const BODY=[
[-6.55,.05,.10,.07],[-6.38,.04,.48,.25],[-5.94,-.04,.79,.45],
[-4.92,-.07,1.04,.81],[-3.63,-.05,1.22,1.22],[-2.55,-.03,1.32,1.39],
[-1.15,.02,1.25,1.35],[.45,.08,1.03,1.14],[1.82,.11,.78,.87],
[2.85,.08,.60,.69],[4.1,.04,.36,.52],[5.3,.01,.22,.39],[6.15,.0,.18,.29],[6.83,0,.09,.075]]
const FLUKE=[
[0.,6.5,.53,.19],[.22,6.72,.77,.17],[.7,6.93,.73,.139],
[1.23,7.11,.64,.105],[1.84,7.3,.43,.072],[2.3,7.48,.21,.037],[2.63,7.78,.018,.008]]
const FIN=[
[.9,-2.46,.47,.23],[1.57,-2.22,.57,.19],[2.32,-1.87,.42,.14],
[3.12,-1.30,.37,.093],[4.02,-.59,.23,.05],[4.61,.1,.025,.012]]
const DORSAL=[[.73,2.0,.92,.21],[.94,2.11,.54,.18],[1.18,2.35,.24,.12],[1.36,2.51,.13,.06],[1.4,2.66,.014,.015]]
func _init():
	if meshes.is_empty():
		loft("Back",BODY,0,1.)
		for side in [-1.,1.]:
			loft("Fluke"+str(int(side)),FLUKE,1,side)
			loft("Flipper"+str(int(side)),FIN,2,side)
		loft("Dorsal",DORSAL,3,1.)
	for key in meshes:
		var part=MeshInstance3D.new();part.name=key;part.mesh=meshes[key];add_child(part)
static func profile(data:Array,i:int)->Vector4:
	var r:Array=data[clampi(i,0,data.size()-1)]
	return Vector4(r[0],r[1],r[2],r[3])
static func loft(key:String,data:Array,kind:int,side:float):
	var mesh:=SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:int=(data.size()-1)*6+1
	var facets:=52 if kind==0 else 22
	for row in rings:
		var idx:=int(row/6)
		var r:=profile(data,idx).cubic_interpolate(profile(data,idx+1),profile(data,idx-1),profile(data,idx+2),float(row%6)/6.)
		for i in facets:
			var c:=cos(TAU*i/facets);var s:=sin(TAU*i/facets)
			var p:=Vector3(r.z*c,r.y+r.w*s,r.x)
			if kind==0 and r.x< -3.6:
				# Rows of rostral tubercles along the upper jaw and the midline.
				var nodes:=pow(.5+.5*cos(15.4*r.x+1.4*c),5.)*maxf(exp(-c*c*70.),exp(-pow((absf(c)-.87)*10.,2.)))
				if s>0.:p+=Vector3(c,s,0)*(.104*nodes)
			if kind==1:
				p=Vector3(side*r.x,r.w*s+.095*r.x*r.x-.21*r.x,r.y+c*r.z+.045*pow(maxf(c,0.),4.)*sin(r.x*23.))
			if kind==2:
				p=Vector3(side*r.x,-.30-r.x*.28+s*r.w,r.y+r.z*c+.065*sin(14.*r.x)*maxf(-c,0.))
			if kind==3:p=Vector3(s*r.w,r.x,r.y+c*r.z)
			mesh.add_vertex(p)
	for j in rings-1:
		for i in facets:
			var a:=j*facets+i;var b:=j*facets+(i+1)%facets
			var flip:bool=(kind in [1,2] and side>0.)
			for k in ([a,b,a+facets,b,b+facets,a+facets] if flip else [a,a+facets,b,b,a+facets,b+facets]):mesh.add_index(k)
	mesh.generate_normals()
	meshes[key]=mesh.commit()
