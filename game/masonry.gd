extends RefCounted
# World-space tiled stone, planking, and slate. Adjacent fittings share surfaces and draw calls.
var surfaces={}
var mats={}
var baked_shells=false
var tile_writer=false
var tiles={}
static var templates:Dictionary={}
func _init():
	if not templates.is_empty():
		for k in templates:mats[k]=templates[k].duplicate()
		return
	var recipes={
		"stone":["stone","#d3b99a"],"brick":["brick","#e7bd9e"],"wood":["wood","#a99986"],
		"plank":["deck","#a8a9a5"],"roof":["roof","#bc7960"],"slate":["roof","#666e78"],
		"cream":["stone","#f0debb"],"road":["quay_cobbles","#d9cdb8"],"sand":["land","#b7a98c"],
		"canvas":["sailcloth","#c0a578"],"vine":["land","#729359"],"fresh":["land","#a8b375"],"clay":["stone","#a35f43"],"green":["land","#8d9763"],"iron":["wood","#4c5653"],"glass":["wood","#405654"],
		"red":["wood","#a94338"],"white":["wood","#e9e1c6"],"grass":["land","#859558"]}
	for k in recipes:
		var m=StandardMaterial3D.new()
		m.albedo_texture=load("res://assets/"+recipes[k][0]+".jpg");m.albedo_color=Color(recipes[k][1]);m.roughness=.88
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode=BaseMaterial3D.CULL_DISABLED;mats[k]=m
	for key in ["wood","plank","brick"]:
		var family="brick_wall_001" if key=="brick" else "brown_planks_03"
		var diffuse="_diffuse" if key=="brick" else "_diff"
		var material:StandardMaterial3D=mats[key]
		material.albedo_texture=load("res://art/surfaces/"+family+diffuse+"_1k.jpg")
		material.normal_enabled=true
		material.normal_texture=load("res://art/surfaces/"+family+"_nor_gl_1k.jpg")
		material.normal_scale=.80
		material.albedo_color=Color("#c6b29b") if key=="wood" else Color("#ddcdb6")
	for entry in [["stripe","#a06337"],["linen","#d5c6a3"],["selvage","#4c6765"],["tar","#49433a"],["wetstone","#8a8b78"]]:
		var tint:StandardMaterial3D=mats["canvas" if entry[0] in ["stripe","linen","selvage"] else "stone"].duplicate()
		tint.albedo_color=Color(entry[1]);mats[entry[0]]=tint
	var signpaint=StandardMaterial3D.new();signpaint.albedo_color=Color("#34483e");signpaint.roughness=.83;mats["signpaint"]=signpaint
	for key in ["road","sand","walking_plank"]:
		var source:StandardMaterial3D=mats["plank" if key=="walking_plank" else key]
		var mat=ShaderMaterial.new();mat.shader=preload("res://shaders/harbor_wet.gdshader")
		mat.set_shader_parameter("base_map",source.albedo_texture)
		mat.set_shader_parameter("tint",source.albedo_color)
		mat.set_shader_parameter("response",1.0 if key=="road" else (.77 if key=="sand" else .43))
		if key=="walking_plank":
			mat.set_shader_parameter("grain",true);mat.set_shader_parameter("grain_map",source.normal_texture)
		mats[key]=mat
	mats["iron"].roughness=.58;mats["iron"].metallic=.52

	for k in mats:templates[k]=mats[k].duplicate()

# Limewashed masonry, glazed panes and fired clay stay distinct at ground level.
func royal_finishes():
	mats["road"] = preload("res://art/royal/ground/quay_stone.tres")
	mats["sand"] = preload("res://art/royal/ground/lane_gravel.tres")
	for entry in [["cream","plastered_wall_02","#e9ddc1"],["roof","roof_tiles_14","#ba9381"]]:
		var mat:StandardMaterial3D=mats[entry[0]]
		mat.albedo_texture=load("res://art/surfaces/"+entry[1]+"_diff_1k.jpg")
		mat.normal_enabled=true;mat.normal_texture=load("res://art/surfaces/"+entry[1]+"_nor_gl_1k.jpg")
		mat.normal_scale=.67;mat.albedo_color=Color(entry[2])
	for key in ["glass","white"]:
		var mat:StandardMaterial3D=mats[key];mat.albedo_texture=null
		mat.albedo_color=Color("#314d4b") if key=="glass" else Color("#d7c8a7")
		mat.roughness=.27 if key=="glass" else .80

func tri(k:String,a:Vector3,b:Vector3,c:Vector3):
	if baked_shells:return
	var surfaces_here=surfaces
	if tile_writer:
		var cell=Vector2i(floori((a.x+b.x+c.x)/240.),floori((a.z+b.z+c.z)/240.))
		if not tiles.has(cell):tiles[cell]={}
		surfaces_here=tiles[cell]
	var n=(b-a).cross(c-a).normalized()
	if n.length_squared()<.1:return
	if not surfaces_here.has(k):
		var s=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(mats[k]);surfaces_here[k]=s
	var surf:SurfaceTool=surfaces_here[k]
	for p in [a,c,b]:
		var uv=Vector2(p.x,p.z) if abs(n.y)>.65 else (Vector2(p.z,-p.y) if abs(n.x)>abs(n.z) else Vector2(p.x,-p.y))
		surf.set_normal(n);surf.set_uv(uv*(.34 if k!="road" else .42));surf.add_vertex(p)
func face(k,a,b,c,d):tri(k,a,b,c);tri(k,a,c,d)
func box(k:String,p:Vector3,sz:Vector3,yaw:=0.):
	var a=[];var basis=Basis(Vector3.UP,yaw)
	for y in [-1,1]:
		for pair in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			a.append(p+basis*Vector3(pair.x*sz.x,y*sz.y,pair.y*sz.z)*.5)
	for f in [[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]]:
		face(k,a[f[0]],a[f[1]],a[f[2]],a[f[3]])
func roof(p:Vector3,width:float,depth:float,rise:float,k:String):
	var a=p+Vector3(-width/2,0,-depth/2);var b=p+Vector3(width/2,0,-depth/2)
	var c=p+Vector3(width/2,0,depth/2);var d=p+Vector3(-width/2,0,depth/2)
	var e=p+Vector3(0,rise,-depth/2);var f=e+Vector3.BACK*depth
	face(k,a,d,f,e);face(k,e,f,c,b);tri("cream",a,e,b);tri("cream",d,c,f)
func cap(p:Vector3,rad:float,height:float,k:String,sides:=8):
	for j in sides:
		var a=TAU*j/sides;var b=TAU*(j+1)/sides
		tri(k,p+Vector3(cos(b)*rad,0,sin(b)*rad),p+Vector3(cos(a)*rad,0,sin(a)*rad),p+Vector3.UP*height)
func rod(k:String,a:Vector3,b:Vector3,wide:float):
	var d=b-a;var ref=Vector3.UP if abs(d.normalized().y)<.92 else Vector3.RIGHT
	var u=d.cross(ref).normalized()*wide*.5;var v=d.normalized().cross(u);var xs=[u+v,-u+v,-u-v,u-v]
	for n in 4:face(k,a+xs[n],a+xs[(n+1)%4],b+xs[(n+1)%4],b+xs[n])
func deck(x0:float,x1:float,z:float,w:float):
	var y=1.42
	box("wood",Vector3((x0+x1)/2,y-.26,z),Vector3(x1-x0,.44,w-.12))
	var count=ceili((x1-x0)/.36)
	for j in count:
		var dx=(x1-x0)/count
		box("walking_plank",Vector3(x0+dx*(j+.5),y-.025,z),Vector3(dx-.012,.095,w))
	for side in [-1,1]:
		var zz=z+side*(w*.5-.14)
		for j in range(ceili((x1-x0)/4.)+1):
			var xx=lerpf(x0,x1,j/float(ceili((x1-x0)/4.)))
			box("wood",Vector3(xx,-.10,zz),Vector3(.23,3.35,.23))
func bollard(p:Vector3):
	box("wood",p+Vector3.UP*.42,Vector3(.31,.84,.31))
	box("iron",p+Vector3.UP*.66,Vector3(.34,.085,.34))
	box("wood",p+Vector3.UP*.78,Vector3(.60,.14,.23))
func coil(p:Vector3,r:float):
	var last=p
	for j in 57:
		var a=float(j)*TAU/17.;var radius=r*(.44+.55*float(j)/56.)
		var next=p+Vector3(cos(a)*radius,.02*j/56.,sin(a)*radius)
		if j:rod("cream",last,next,.045)
		last=next
func crane(p:Vector3,idx:int):
	var reach=3.4 if idx in [1,2,5,12] else 4.7
	box("stone",p+Vector3.UP*.15,Vector3(1.28,.30,1.3))
	box("wood",p+Vector3.UP*2.9,Vector3(.41,5.8,.43))
	for y in [.54,1.95,4.86,5.62]:box("iron",p+Vector3.UP*y,Vector3(.44,.15,.46))
	var top=p+Vector3(0,5.42,0);var end=p+Vector3(reach,6.24,0)
	rod("wood",top,end,.31);rod("wood",p+Vector3.UP*2.65,end-Vector3(.38,.1,0),.24)
	rod("iron",p+Vector3.UP*5.87,end,.055)
	rod("cream",end,end-Vector3.UP*3.8,.042)
	rod("cream",end-Vector3(.18,0,0),end-Vector3(.18,3.8,0),.042)
	box("iron",end-Vector3(.09,3.8,0),Vector3(.28,.21,.13))
	rod("iron",p+Vector3(0,1.5,-.55),p+Vector3(0,1.5,.55),.16)
	rod("wood",p+Vector3(0,1.5,.53),p+Vector3(.30,1.94,.53),.10)
	rod("wood",p+Vector3(.30,1.94,.53),p+Vector3(.30,1.94,.85),.09)
func stockade(p:Vector3,r:float,idx:int,name_text:String,port=null):
	var n=4 if idx in [4,7,9,10,14] else 5 if idx in [0,11] else 6
	var h=5.8 if idx in [3,4,9,10] else 4.2
	var material="brick" if idx in [0,14] else "stone"
	var points=[]
	for j in n:
		var a=(j+.49)*TAU/n;var radial=r*(.81 if j==0 and idx in [0,3] else 1.)
		var c=p+Vector3(cos(a),0,sin(a))*radial;points.append(c)
		var tip=c+Vector3(cos(a),0,sin(a))*2.2
		box(material,tip+Vector3.UP*(h*.52-(.45 if idx==0 else 0.)),Vector3(5.2,h*1.04+(.9 if idx==0 else 0.),5.2),-a-.25)
		if idx==0:port.occupy(Vector2(tip.x,tip.z),Vector2(5.2,5.2),a+.25)
		box("cream",tip+Vector3.UP*(h+.1),Vector3(5.37,.39,5.37),-a-.25)
	for j in n:
		var a:Vector3=points[j];var b:Vector3=points[(j+1)%n];var v=b-a;var ang=-atan2(v.z,v.x);var mid=(a+b)*.5
		if idx==0 and j==0:
			var side=v.normalized()
			var gap=3.6;var wing=(v.length()-gap)*.5
			for sign_dir in [-1,1]:
				var center=mid+side*sign_dir*(wing+gap)*.5
				box(material,center+Vector3.UP*(h*.50-.45),Vector3(wing,h+.90,2.15),ang)
				port.occupy(Vector2(center.x,center.z),Vector2(wing,2.15),-ang)
				var jamb=mid+side*sign_dir*(gap*.50+.22)
				for course in 7:
					box("stone",jamb+Vector3.UP*(course*.43+.17),Vector3(.58 if course%2 else .79,.405,2.42),ang)
			box("stone",mid+Vector3.UP*3.19,Vector3(gap+.6,.43,2.57),ang)
			box(material,mid+Vector3.UP*3.79,Vector3(gap+.6,.8,2.2),ang)
		else:
			box(material,mid+Vector3.UP*(h*.50-(.45 if idx==0 else 0.)),Vector3(v.length(),h+(.9 if idx==0 else 0.),2.15),ang)
			if idx==0:port.occupy(Vector2(mid.x,mid.z),Vector2(v.length(),2.15),-ang)
		box("cream",mid+Vector3.UP*(h+.04),Vector3(v.length()+.1,.35,2.36),ang)
		for k in range(2,ceili(v.length())-1,3):box(material,a+v.normalized()*k+Vector3.UP*(h+.43),Vector3(1.7,.67,1.75),ang)
	box("cream",p+Vector3.UP*2.5,Vector3(r*.65,5.,r*.42));roof(p+Vector3.UP*5.,r*.68,r*.48,2.1,"roof")
	if idx==0:port.occupy(Vector2(p.x,p.z),Vector2(r*.65,r*.42),0.)
	var pole=p+Vector3(0,0,-r*.55);rod("wood",pole,pole+Vector3.UP*(h+5.),.17)
	box("red",pole+Vector3(1.02,h+4.15,0),Vector3(2.04,1.27,.08))
	if name_text=="El Morro" or name_text=="San Pedro de la Roca":
		box("stone",p+Vector3(0,3,-r*.72),Vector3(8,6.,7));box("cream",p+Vector3(0,7,-r*.72),Vector3(6.4,2.1,5.6))
func meeting(p:Vector3,civic:bool,idx:int):
	var w=12. if civic else 8.4;var deep=19. if civic else (17. if idx in [0,4,8] else 13.)
	var h=8.6 if civic else 6.4;var wall="brick" if civic or idx in [12,13,15] else "cream"
	box(wall,p+Vector3.UP*h*.5,Vector3(w,h,deep));roof(p+Vector3.UP*h,w+.8,deep+.8,3.0,"slate" if idx>=11 and idx!=16 else "roof")
	for s in [-1,1]:
		for j in range(1,6):
			var z=deep*(j/6.-.5)
			for tier in (2 if civic else 1):
				var y=2.6+tier*3.
				box("cream",p+Vector3(s*(w*.5+.045),y,z),Vector3(.18,2.04,1.23))
				box("glass",p+Vector3(s*(w*.5+.14),y,z),Vector3(.065,1.83,1.02))
				box("white",p+Vector3(s*(w*.5+.19),y,z),Vector3(.04,.07,1.02))
				box("white",p+Vector3(s*(w*.5+.19),y,z),Vector3(.04,1.82,.06))
	var t=p+Vector3(0,0,deep*(0.17 if civic else .40));var th=h+(5.3 if civic else 3.8)
	box(wall,t+Vector3.UP*th*.5,Vector3(3.65,th,3.65));box("cream",t+Vector3.UP*th,Vector3(4.05,.4,4.05))
	for sx in [-1,1]:
		for sz in [-1,1]:box("cream",t+Vector3(sx*1.34,th+1.18,sz*1.34),Vector3(.37,2.3,.37))
	box("cream",t+Vector3.UP*(th+2.4),Vector3(3.45,.32,3.45));cap(t+Vector3.UP*(th+2.55),2.40,4.0 if civic else 3.5,"slate",4)
	if idx==0 and not civic:
		box("stone",p-Vector3.UP*.34,Vector3(w+.34,1.08,deep+.34))
		box("white",p+Vector3.UP*.21,Vector3(w+.39,.15,deep+.39))
		for s in [-1,1]:
			for z in [-deep*.5+.21,-deep/3.,deep/3.,deep*.5-.21]:
				box("cream",p+Vector3(s*(w*.5+.075),h*.50,z),Vector3(.28,h,.44))
				box("white",p+Vector3(s*(w*.5+.1),h-.33,z),Vector3(.36,.24,.61))
			for j in range(1,6):
				var z=deep*(j/6.-.5)
				box("white",p+Vector3(s*(w*.5+.22),1.54,z),Vector3(.32,.14,1.46))
				box("white",p+Vector3(s*(w*.5+.22),3.67,z),Vector3(.27,.16,1.46))
			for k in 6:
				box("wood",t+Vector3(s*1.37,th+.49+k*.29,0.),Vector3(.12,.13,2.24))
				box("wood",t+Vector3(0.,th+.49+k*.29,s*1.37),Vector3(2.24,.13,.12))
		var door=p+Vector3(w*.5+.37,0,0)
		box("white",door+Vector3.UP*1.83,Vector3(.40,3.50,2.14))
		for sign_dir in [-1,1]:
			box("wood",door+Vector3(.24,1.65,.44*sign_dir),Vector3(.17,2.95,.85))
			for y in [.86,2.05]:box("wood",door+Vector3(.337,y,.44*sign_dir),Vector3(.065,.78,.57))
			box("iron",door+Vector3(.39,1.47,.12*sign_dir),Vector3(.09,.12,.07))
		box("cream",door+Vector3(0,3.49,0),Vector3(.89,.20,2.63))
		for i in 3:
			box("stone",door+Vector3(.25+i*.28,.075-i*.095,0),Vector3(.99,.32,2.52))
func yard(p:Vector3,idx:int):
	for j in 3:
		var c=p+Vector3(-4.+j*3.3,0,1.)
		for sx in [-1,1]:
			for sz in [-1,1]:box("wood",c+Vector3(sx*1.12,1.3,sz*1.6),Vector3(.11,2.6,.11))
		roof(c+Vector3.UP*2.55,2.75,3.7,.7,"roof" if idx in [3,4,8] else "plank")
		box("plank",c+Vector3.UP*.82,Vector3(2.23,.13,2.1))
func vessel(p:Vector3,r:float,h:float,material:String):
	var radii=[.60,.98,1.,.75,.77]
	var tiers=[0.,.15,.64,.91,1.]
	for j in 12:
		var d=Vector3(cos(j*TAU/12.),0,sin(j*TAU/12.))
		var next=Vector3(cos((j+1)*TAU/12.),0,sin((j+1)*TAU/12.))
		for ring in 4:
			var a=p+Vector3.UP*tiers[ring]*h;var b=p+Vector3.UP*tiers[ring+1]*h
			face(material,a+d*r*radii[ring],b+d*r*radii[ring+1],b+next*r*radii[ring+1],a+next*r*radii[ring])
		tri("wood",p+Vector3.UP*h,p+Vector3.UP*h+next*r*.77,p+Vector3.UP*h+d*r*.77)
func planter(p:Vector3):
	vessel(p,.26,.46,"clay")
	var stem=p+Vector3.UP*.44
	for j in 9:
		var a=j*2.4;var height=.46+.42*(j%4)/3.
		var end=stem+Vector3(cos(a)*.21,height,sin(a)*.21);rod("vine",stem,end,.022)
		for layer in 3:
			var q=stem.lerp(end,.47+.16*layer)
			for side in [-1,1]:
				var tip=q+Vector3(cos(a+side*1.1)*.16,.09,sin(a+side*1.1)*.16)
				var mid=(tip+q)*.5+Vector3.UP*.044;var tangent=Vector3(-(tip-q).z,0,(tip-q).x)*.29
				var rib:Vector3=mid+Vector3.UP*.013
				var color:="fresh" if (j+layer)%3==0 else "vine"
				tri(color,q,mid+tangent,rib);tri(color,rib,mid+tangent,tip)
				tri(color,q,rib,mid-tangent);tri(color,rib,tip,mid-tangent)
func frontage(kind:int)->Mesh:
	var p=Vector3.ZERO
	if kind==0:
		for j in 9:
			var x=j*.22-.86
			box("wood",Vector3(x,.50,.03),Vector3(.13,.93+.06*sin(j),.05))
		for y in [.32,.76]:box("wood",Vector3(0,y,0),Vector3(1.95,.11,.08))
		planter(Vector3(.99,0,.30));planter(Vector3(-.61,0,.32))
	elif kind==1:
		for x in [-.90,.90]:
			rod("wood",Vector3(x,0,.17),Vector3(x,2.24,.17),.075)
			rod("wood",Vector3(x,2.47,-.62),Vector3(x,2.23,.23),.06)
		for j in 6:
			var x=-1.+j/3.
			face("canvas" if j%3 else "cream",Vector3(x,2.48,-.62),Vector3(x+1./3.,2.48,-.62),Vector3(x+1./3.,2.22,.31),Vector3(x,2.22,.31))
			face("canvas" if j%3 else "cream",Vector3(x,2.22,.31),Vector3(x+1./3.,2.22,.31),Vector3(x+1./3.,2.08,.33),Vector3(x,2.08,.33))
		box("plank",Vector3(0,.78,.02),Vector3(1.86,.105,.70))
		for x in [-.76,.76]:
			for z in [-.20,.22]:box("wood",Vector3(x,.38,z),Vector3(.10,.76,.10))
		for j in 6:vessel(Vector3(-.65+j*.25,.84,.05),.085,.18+.04*(j%3),"clay" if j%3 else "cream")
	elif kind==2:
		for j in 3:
			var x=(j-1)*.55;vessel(Vector3(x,0,.12*(j%2)),.27,.67,"wood")
			for y in [.13,.49]:box("iron",Vector3(x,y,.12*(j%2)),Vector3(.44,.036,.40))
		box("plank",Vector3(.80,.18,.12),Vector3(.31,.36,.44));planter(Vector3(-.74,0,.59))
	elif kind==3:
		box("wood",Vector3(0,.46,0),Vector3(1.6,.11,.43))
		for x in [-.62,.62]:box("wood",Vector3(x,.24,0),Vector3(.12,.47,.35))
		planter(Vector3(1.15,0,.06))
	else:
		box("wood",Vector3(-.55,1.35,0),Vector3(.13,2.70,.14))
		rod("iron",Vector3(-.55,2.,0),Vector3(.43,2.55,0),.055)
		box("wood",Vector3(0,2.56,0),Vector3(1.19,.10,.13))
		for x in [-.26,.36]:rod("iron",Vector3(x,2.52,0),Vector3(x,2.32,0),.025)
		box("wood",Vector3(.04,2.14,0),Vector3(.91,.40,.12))
		box("cream",Vector3(.04,2.14,.070),Vector3(.63,.06,.017))
		planter(Vector3(.16,0,.13))
	return assembled()
func assembled()->Mesh:
	var mesh=ArrayMesh.new()
	for key in surfaces:
		var surface:SurfaceTool=surfaces[key]
		if key=="walking_plank" or (mats[key] is StandardMaterial3D and mats[key].normal_enabled):surface.generate_tangents()
		surface.index();surface.commit(mesh)
	surfaces.clear()
	return mesh
func flush(parent:Node3D):
	if baked_shells:
		parent.add_child(load("res://art/royal/fixed_quays.scn").instantiate())
		return
	if tile_writer:
		var holder=Node3D.new();holder.name="StreetsAndQuays"
		for cell in tiles:
			surfaces=tiles[cell]
			var part=MeshInstance3D.new();part.mesh=assembled();holder.add_child(part);part.owner=holder
		var scene=PackedScene.new();scene.pack(holder)
		var err=ResourceSaver.save(scene,"res://art/royal/fixed_quays.scn",ResourceSaver.FLAG_COMPRESS)
		print("Baked street and quay tiles ", tiles.size(), " result ",err);holder.free()
		return
	var mesh=assembled()
	if mesh.get_surface_count():
		var n=MeshInstance3D.new();n.mesh=mesh;parent.add_child(n)

# Canvas hangs between its wall rail and the outer spar. Thin hems cast their own shadows.
func porch(p:Vector3,frame:Basis,width:float,shop:bool):
	var depth=2.00 if shop else 1.55
	var panels=12 if shop else 10
	for strip in panels:
		var cloth="linen" if not shop or strip%3!=0 else "selvage"
		for band in 4:
			var corners=[]
			for uv in [Vector2(strip,band),Vector2(strip+1,band),Vector2(strip+1,band+1),Vector2(strip,band+1)]:
				var u=uv.x/panels;var v=uv.y*.25
				var y=3.48-.62*v-.22*sin(PI*v)+.045*sin(PI*u*panels*.5)*v
				corners.append(p+frame*Vector3((u-.5)*width,y,v*depth))
			face(cloth,corners[0],corners[1],corners[2],corners[3])
			if band==3:
				var c:Vector3=corners[2];var d:Vector3=corners[3]
				var dip=.17+.025*sin(strip*1.8)
				face(cloth,c,d,d-Vector3.UP*dip,c-Vector3.UP*dip)
				tri(cloth,c-Vector3.UP*dip,d-Vector3.UP*dip,(c+d)*.5-Vector3.UP*(dip+.085))
	for side in [-1,1]:
		var x=(width*.5-.11)*side
		var tip=p+frame*Vector3(x,2.83,depth)
		rod("wood",p+frame*Vector3(x,2.0,.05),tip,.10)
		rod("wood",p+frame*Vector3(x,3.46,.02),tip,.095)
		rod("iron",p+frame*Vector3(x,3.50,-.02),p+frame*Vector3(x,3.50,.19),.14)
	rod("wood",p+frame*Vector3(-width*.5,2.82,depth),p+frame*Vector3(width*.5,2.82,depth),.09)

func quay_edge(front:float):
	var rng:=RandomNumberGenerator.new();rng.seed=1731
	for row in 4:
		var z=-53.
		while z<52.998:
			var span=minf(rng.randf_range(1.18,2.05),53.-z)
			var height=.49
			var y=-.48+row*height
			box("wetstone" if row<2 else "stone",Vector3(front+rng.randf_range(.02,.09),y,z+span*.5),Vector3(.24,height-.022,span-.023))
			z+=span
	for j in 53:
		box("cream",Vector3(front+.012,1.31,-52.+j*2),Vector3(.47,.17,1.978))
	for j in range(-48,51,7):
		var base=Vector3(front+.20,-.45,j)
		rod("tar",base-Vector3.UP*.9,base+Vector3.UP*1.98,.34)
		for h in [1.55,1.76]:rod("iron",base+Vector3.UP*h,base+Vector3.UP*(h+.075),.369)
		if j%2==0:
			rod("wood",base+Vector3(0,.25,.10),base+Vector3(0,1.43,2.83),.15)

func loading_gear(p:Vector3,frame:Basis):
	# Door head, cantilever beam, two sheaves, and a hanging double purchase.
	var y=4.42
	var block=p+frame*Vector3(0,y,2.13)
	rod("wood",p+frame*Vector3(0,y,-.2),block+frame*Vector3(0,0,.38),.23)
	for sign_side in [-1,1]:
		rod("wood",p+frame*Vector3(sign_side*.86,y-1.03,0),block,.13)
		rod("iron",block+frame*Vector3(sign_side*.10,.09,0),block+frame*Vector3(sign_side*.10,-.34,0),.049)
	var lower=block-Vector3.UP*1.58
	for z in [-.10,.10]:
		rod("canvas",block+frame*Vector3(0,-.30,z),lower+frame*Vector3(0,.20,z),.032)
	for offset in [block-Vector3.UP*.27,lower+Vector3.UP*.12]:
		for side in [-1,1]:
			var edge=offset+frame*Vector3(.083*side,0,0)
			rod("wood",edge-Vector3.UP*.14,edge+Vector3.UP*.14,.122)
		rod("iron",offset+frame*Vector3(-.13,0,0),offset+frame*Vector3(.13,0,0),.065)
	rod("iron",lower,lower-Vector3.UP*.22,.045)
	rod("iron",lower-Vector3.UP*.22,lower+frame*Vector3(0,-.26,.12),.045)
	rod("iron",lower+frame*Vector3(0,-.26,.12),lower+frame*Vector3(0,-.16,.16),.045)
