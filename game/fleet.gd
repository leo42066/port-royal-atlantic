extends Node3D
const KINDS=["trader","shallop","ketch","merchant","fluyt","galleon","escort"]
const NAMES=["Jamaican coastal sloop","New England shallop","Two-masted trading ketch","Atlantic merchantman","Dutch fluyt","Spanish fleet galleon","English naval escort"]
const SLOTS=[16,8,40,100,160,240,64]
const PRICES=[350,225,850,4200,6500,16000,0]
const LENGTH=[10.5,8.,15.,24.,28.,34.,31.]
const BEAM=[3.3,2.6,5.76,7.,8.8,9.,8.]
const MASTS=[[],[[-1.4,8.]],[[-2.6,15.],[3.6,10.]],[[-6.,19.],[.6,22.],[7.2,14.]],[[-7.,22.],[.7,25.],[8.4,17.]],[[-8.5,26.],[.8,30.],[10.2,19.]],[[-7.75,24.],[.75,27.],[9.3,18.]]]
var kind=0
var sloop
var shallop
var ketch
var merchant
var ocean_rig
var traffic_rig
var cargo_rig
var rudder_input:=0.
var legacy
var yards:Array=[]
var square_mat:ShaderMaterial
var sails_mat:ShaderMaterial
var loose:=Node3D.new()
var cached=""
var tack:=0.0
func build(id:int,player_detail:=true):
	kind=id
	add_child(loose)
	if id==0 and player_detail:
		sloop=preload("res://art/sloop/sloop_rig.gd").new()
		add_child(sloop)
		sloop.build()
		return
	if id==1 and player_detail:
		shallop=preload("res://art/shallop/shallop_rig.gd").new()
		add_child(shallop)
		shallop.build()
		return
	if id==2 and player_detail:
		ketch=preload("res://art/ketch/ketch_rig.gd").new();add_child(ketch);ketch.build();cargo_rig=ketch;return
	if id==3 and player_detail:
		merchant=preload("res://art/merchant/merchant_rig.gd").new();add_child(merchant);merchant.build();cargo_rig=merchant;return
	if id>=4:
		if player_detail:
			ocean_rig=preload("res://art/atlantic_fleet/ocean_rig.gd").new()
			add_child(ocean_rig);ocean_rig.configure(KINDS[id]);ocean_rig.build();cargo_rig=ocean_rig
		else:
			traffic_rig=preload("res://art/atlantic_fleet/distant.gd").new()
			add_child(traffic_rig);traffic_rig.build(KINDS[id])
		return
	var mesh:PackedScene=preload("res://art/merchant/merchant_structure.glb") if id==3 else load("res://assets/"+str(KINDS[id])+".glb")
	var hull=mesh.instantiate()
	add_child(hull)
	if id<3:close_stern(hull,id)
	if id!=3:preload("res://ship_surface.gd").dress(hull)
	legacy=preload("res://rig.gd").new()
	add_child(legacy)
	legacy.ready_rig()
	if id==0:return
	legacy.visible=false;sails_mat=legacy.textile;square_mat=sails_mat.duplicate();square_mat.set_shader_parameter("square_rig",true)
	var wood=StandardMaterial3D.new();wood.albedo_texture=preload("res://assets/wood.jpg")
	var length:float=LENGTH[id]
	for i in MASTS[id].size():
		var mast=MASTS[id][i];var z:float=mast[0];var he:float=mast[1]
		var root=Node3D.new();add_child(root);root.position=Vector3(0,2.9,z)
		if id<3 or i==2:
			var sail=MeshInstance3D.new();sail.mesh=legacy.sail_mesh(Vector3.ZERO,Vector3(0,.2,length*.33),Vector3(0,he*.61,0),Vector3(0,he*.74,length*.12));sail.material_override=sails_mat;root.add_child(sail)
			for ends in [[Vector3.ZERO,Vector3(0,.18,length*.335)],[Vector3(0,he*.61,0),Vector3(0,he*.74,length*.12)]]:
				var pole=legacy.line_mesh(.067,wood);root.add_child(pole);legacy.span(pole,ends[0],ends[1])
		else:
			for level in 2:
				var ht=he*(.54+level*.28);var breadth=float(BEAM[id])*(.83-level*.15)
				var cloth=MeshInstance3D.new();cloth.mesh=legacy.sail_mesh(Vector3(-breadth*1.12,ht-he*.28,.71),Vector3(breadth*1.12,ht-he*.28,.71),Vector3(-breadth,ht,0),Vector3(breadth,ht,0));cloth.material_override=square_mat;root.add_child(cloth)
				var pole=legacy.line_mesh(.093,wood);root.add_child(pole);legacy.span(pole,Vector3(-breadth*1.10,ht,0),Vector3(breadth*1.10,ht,0))
		yards.append(root)
func deck_height()->float:
	if cargo_rig:return cargo_rig.deck_y(0.,0.)
	if shallop:return shallop.sole(0.)
	return 1.08 if kind==0 else float(BEAM[kind])*.19+.12
func animate(dt:float,trim:float,wind:float,hoist:float,t:float):
	# Wind dead astern can wander a degree either side. Keep the boom on its
	# current side until a gybe actually fills the opposite face of the sail.
	if tack==0. or (absf(wind)<deg_to_rad(174.) and absf(wind)>deg_to_rad(2.)):
		tack=-1. if wind<0. else 1.
	wind=tack*absf(wind)
	if sloop:
		sloop.animate(dt,trim,wind,hoist,t,rudder_input)
		return
	if shallop:
		shallop.animate(dt,trim,wind,hoist,t,rudder_input)
		return
	if traffic_rig:traffic_rig.animate(dt,trim,wind,hoist,t);return
	if cargo_rig:
		cargo_rig.animate(dt,trim,wind,hoist,t,rudder_input);return
	if kind==0:
		legacy.update_rig(dt,trim,wind,hoist,maxf(0,1-absf(wind)),t,false,false);return
	sails_mat.set_shader_parameter("clock",t);sails_mat.set_shader_parameter("side",-tack);sails_mat.set_shader_parameter("luff",maxf(0,1-absf(wind)))
	square_mat.set_shader_parameter("clock",t);square_mat.set_shader_parameter("side",cos(wind));square_mat.set_shader_parameter("luff",maxf(0,1-absf(wind)))
	for yard in yards:
		yard.rotation.y=lerp_angle(yard.rotation.y,-signf(wind)*trim*(1.1 if kind<3 else .53),1-exp(-dt*2))
		yard.scale.y=maxf(.09,hoist)
func display_hold(lots:Array,goods:Dictionary):
	if cargo_rig:return # Manifested cargo lives in the modeled hold.
	var sig=""
	for l in lots:
		if l.aboard:sig+=str(l.id)+":"+str(l.aboard)+" "
	if sig==cached:return
	cached=sig
	for c in loose.get_children():loose.remove_child(c);c.queue_free()
	var n=0;var max_show=SLOTS[1] if shallop else clampi(roundi(float(LENGTH[kind])*.8),4,24)
	for l in lots:
		for j in mini(int(l.aboard),max_show-n):
			var cask=goods.get(l.good,["Barrel" if l.good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0]=="Barrel";var c=(preload("res://assets/cask.glb") if cask else preload("res://assets/wooden_crate_01.glb")).instantiate()
			if cask:preload("res://ship_surface.gd").dress(c)
			loose.add_child(c);c.scale=Vector3.ONE*.72;c.position=Vector3((1 if n%2 else -1)*float(BEAM[kind])*.25,deck_height()+floori(n/8.)*.67,-1.35+floori((n%8)/2.)*.90);n+=1
			if shallop:
				c.position=shallop.cargo_place(n-1)
				# The imported crate has a 2.86x parent transform. Size it to its 59 cm bay.
				if not cask:c.scale=Vector3.ONE*.252
			elif sloop:
				var cargo_z:float=[-2.36,-.74,1.19,2.16][floori((n-1)/2.)]
				c.position=Vector3((1. if (n-1)%2 else -1.)*.91,1.085,cargo_z)

# The traffic mesh's flat transom had straight sides between keel and rail.
# Loft it from the actual aft station of the planking. Cache once per design.
static var closed_sterns:={}
func close_stern(hull:Node3D,id:int):
	var m:MeshInstance3D=hull.find_children("*","MeshInstance3D",true,false)[0]
	if closed_sterns.has(id):
		m.mesh=closed_sterns[id]
		return
	var old:Mesh=m.mesh
	var aft:float=-INF
	var planks:PackedVector3Array=old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in planks:aft=maxf(aft,point.z)
	var station:={}
	var result:=ArrayMesh.new()
	for i in old.get_surface_count():
		var arrays:Array=old.surface_get_arrays(i)
		var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if i<2:
			for p in v:
				if absf(p.z-aft)>.002:continue
				var row:=roundi(p.y*100.)
				if absf(p.x)>float(station.get(row,Vector2.ZERO).x):station[row]=Vector2(absf(p.x),p.y)
			var keep:=PackedInt32Array()
			for k in range(0,indices.size(),3):
				var planar:=true
				for j in 3:
					if absf(v[indices[k+j]].z-aft)>.002:planar=false
				if not planar:
					for j in 3:keep.append(indices[k+j])
			arrays[Mesh.ARRAY_INDEX]=keep
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(i,old.surface_get_material(i))
	var rows:=station.keys()
	if rows.size()<3:return
	rows.sort()
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(1,rows.size()):
		var a:Vector2=station[rows[k-1]]
		var b:Vector2=station[rows[k]]
		var corners:=[Vector2(-a.x,a.y),Vector2(-b.x,b.y),b,a]
		for j in [0,1,2,0,2,3]:
			var p:Vector2=corners[j]
			strip.set_normal(Vector3.BACK);strip.set_uv(Vector2(p.x*.4,p.y*.5))
			strip.add_vertex(Vector3(p.x,p.y,aft))
	strip.set_material(old.surface_get_material(1))
	strip.commit(result)
	m.mesh=result
	closed_sterns[id]=result
