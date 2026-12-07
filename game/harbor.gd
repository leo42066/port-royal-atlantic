extends Node3D
const Stonework=preload("res://masonry.gd")
const DockContact=preload("res://art/dock_collision.gd")
const PIER=Vector2(-4,0)
const CAST=["porter","clerk","chandler","merchantwoman"]
var atlas
var id:int
var plan:Dictionary
var blockers:Dictionary={}
var people:Array=[]
var loads:=Node3D.new()
var models:Dictionary={}
var cached:Dictionary={}
var foot_bounds:Dictionary={}
var plinths:Array=[]
var label_font=preload("res://assets/title.ttf")
var town_edge
var bounds:=Rect2()
var waterfront=preload("res://world/waterfront.gd").new()
var floor_levels:Dictionary={}
var signs:Array=[]
var moored_hull:=Rect2()
var dock_shapes:Array[Dictionary]=[]
var dock_bounds:=Rect2()
var planting
var boardwalks:Array=[]
var bake_static=false
var bell_tower:Node3D
var lamps:=preload("res://weather/lanterns.gd").new()
func _init():
	add_child(loads)
	add_child(lamps)
func model(key:String,pos:Vector3,parent:Node3D=self)->Node3D:
	if not models.has(key):models[key]=load("res://assets/"+key+".glb")
	var o:Node3D=models[key].instantiate();parent.add_child(o);o.position=pos
	if key in ["merchant","cask"]:preload("res://ship_surface.gd").dress(o)
	return o
func actor(role:String,duty:String,where:Vector3,angle:float,seed_value:float):
	var resident=preload("res://characters/harbor_actor.gd").new()
	add_child(resident);resident.position=where;resident.rotation.y=angle
	resident.configure(role,duty,seed_value);people.append(resident)
	return resident
func mesh_for(key:String)->Mesh:
	if not cached.has(key):
		var path="res://architecture/%02d_%s.glb"%[int(plan.palette),key]
		var scene:PackedScene=load(path)
		var node=scene.instantiate()
		var item=node if node is MeshInstance3D else node.find_children("*","MeshInstance3D",true,false)[0]
		var mesh:Mesh=item.mesh
		if key=="shop":mesh=preload("res://art/provision_crockery.gd").shop_shell(mesh)
		if key.ends_with("_far"):
			var far_material=mesh.surface_get_material(0)
			if far_material is StandardMaterial3D:
				far_material.albedo_color=Color(.80,.78,.75)
				far_material.vertex_color_use_as_albedo=true
		else:
			var base=mesh.surface_get_material(0)
			if base is StandardMaterial3D:
				var mat=ShaderMaterial.new();mat.shader=preload("res://shaders/architecture.gdshader")
				mat.set_shader_parameter("baked",base.albedo_texture)
				mat.set_shader_parameter("timber",preload("res://art/surfaces/brown_planks_03_diff_1k.jpg"))
				mat.set_shader_parameter("timber_n",preload("res://art/surfaces/brown_planks_03_nor_gl_1k.jpg"))
				mat.set_shader_parameter("masonry",preload("res://art/surfaces/brick_wall_001_diffuse_1k.jpg"))
				mat.set_shader_parameter("masonry_n",preload("res://art/surfaces/brick_wall_001_nor_gl_1k.jpg"))
				mat.set_shader_parameter("tiles",preload("res://art/surfaces/roof_tiles_14_diff_1k.jpg"))
				mat.set_shader_parameter("tiles_n",preload("res://art/surfaces/roof_tiles_14_nor_gl_1k.jpg"))
				mat.set_shader_parameter("plaster",preload("res://art/surfaces/plastered_wall_02_diff_1k.jpg"))
				mat.set_shader_parameter("plaster_n",preload("res://art/surfaces/plastered_wall_02_nor_gl_1k.jpg"))
				mat.set_shader_parameter("box_min",mesh.get_aabb().position)
				mat.set_shader_parameter("box_max",mesh.get_aabb().end)
				mat.set_shader_parameter("receiving",key=="receiving")
				mat.set_shader_parameter("fitted",not key.begins_with("house"))
				mat.set_shader_parameter("port_royal_shell",id==0 and key.begins_with("house"))
				mesh.surface_set_material(0,mat)
		cached[key]=mesh;node.free()
	return cached[key]
func ground(pos:Vector2)->float:return atlas.height_at(atlas.at(id,pos))
func service(key:String)->Vector2:
	var value=plan.services[key];return Vector2(value[0],value[1])
func position3(pos:Vector2,h:float)->Vector3:return Vector3(pos.x,h,pos.y)
func occupy(center:Vector2,size:Vector2,angle:float):
	var radius=size.length()*.5+.3
	var lo=Vector2i(((center-Vector2.ONE*radius)/24.).floor());var hi=Vector2i(((center+Vector2.ONE*radius)/24.).floor())
	for iz in range(lo.y,hi.y+1):
		for ix in range(lo.x,hi.x+1):
			var key=Vector2i(ix,iz)
			if not blockers.has(key):blockers[key]=[]
			blockers[key].append([center,size*.5,angle])
func label_at(words:String,p:Vector3,rot:float,small:=false):
	var lbl=Label3D.new();lbl.text=words;lbl.font=label_font;lbl.font_size=48;lbl.pixel_size=.0045 if small else .008
	lbl.modulate=Color("#fff3d4");lbl.outline_modulate=Color("#302c23");lbl.outline_size=5
	lbl.position=p;lbl.rotation.y=rot;lbl.visibility_range_end=30 if small else 68;add_child(lbl);signs.append(lbl)
func instanced(mesh:Mesh,transforms:Array,near:float,far:float):
	if transforms.is_empty():return
	var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.use_colors=(near==132 or far==132);mm.instance_count=transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i,transforms[i])
		if mm.use_colors:
			var o:Vector3=transforms[i].origin
			var tints=[Color("#d2b59b"),Color("#c1baa0"),Color("#c2bcb2"),Color("#b5b8ba"),Color("#e0d6b6"),Color("#c4a798")]
			if id==0:tints=[Color("#ba8c71"),Color("#bac295"),Color("#ccc6ad"),Color("#92aba5"),Color("#e7d1ac"),Color("#d2a083")]
			mm.set_instance_color(i,tints[posmod(roundi(o.x*33+o.z*17),tints.size())])
	var item=MultiMeshInstance3D.new();item.multimesh=mm;item.visibility_range_begin=near;item.visibility_range_end=far
	if near>0:item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
# Additional ports paint their surveyed streets directly on the terrain.
# Port Royal and Passage Fort already have dedicated street materials.
func mount_service_sign(role:String,tr:Transform3D,material:Material):
	var english:Dictionary={"office":"Shipping Office","shop":"Provisions","receiving":"Receiving A","yard":"Shipyard"}
	var local:Dictionary=english
	var palette:=int(plan.palette)
	if palette in [6,17]:
		local={"office":"Bureau du Port","shop":"Provisions","receiving":"Entrepôt A","yard":"Charpentier de Marine"}
	elif palette in [5,11]:
		local={"office":"Oficina del Puerto","shop":"Provisiones","receiving":"Almacén A","yard":"Astillero"}
	elif palette==8:
		local={"office":"Havenkantoor","shop":"Proviand","receiving":"Pakhuis A","yard":"Scheepswerf"}
	var bilingual:bool=local[role]!=english[role]
	var height:=3.86 if role=="office" and palette in [5,6,8,11,17] else 2.88 if role=="receiving" else 2.58
	var width:=4.70 if bilingual or role in ["receiving","yard"] else 4.15
	var board:=MeshInstance3D.new()
	var block:=BoxMesh.new()
	block.size=Vector3(width,.81 if bilingual else .57,.085)
	block.material=material
	board.mesh=block
	board.transform=tr.translated_local(Vector3(0,height,1.94 if role=="receiving" else .37))
	add_child(board)
	var lines:Array=[str(local[role]),str(english[role]).to_upper()] if bilingual else [str(local[role]).to_upper()]
	for i in lines.size():
		var word:String=lines[i]
		var paint:=Label3D.new()
		paint.font=label_font
		paint.font_size=96
		var width_px:float=label_font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x
		paint.pixel_size=minf((width-.29)/maxf(1.,width_px),(.43 if i==0 else .30)/96.)
		paint.text=word
		paint.outline_size=2
		paint.modulate=Color("#fff3d4")
		paint.outline_modulate=Color("#29251d")
		paint.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		paint.position=Vector3(0,(.15 if i==0 else -.195) if bilingual else 0.,.047)
		paint.visibility_range_end=100.
		board.add_child(paint);signs.append(paint)

func block_dock(center:Vector2,size:Vector2,angle:=0.):
	var shape:=DockContact.obstacle(center,size,angle)
	dock_bounds=shape.bounds if dock_shapes.is_empty() else dock_bounds.merge(shape.bounds)
	dock_shapes.append(shape)

func build_pier(structure,x0:float,x1:float,z:float,width:float):
	# The paving already covers the landward end of the timber deck.
	var start:=maxf(x0,-float(plan.L)-2.47) if absf(z)<52. else x0
	if start<x1:structure.deck(start,x1,z,width)
	# The end piles project 0.115 m beyond the first and last boards.
	block_dock(Vector2((x0+x1)*.5,z),Vector2(x1-x0+.23,width))

signal advance
var staged_build:=false
var completed:=false
var deadline:=0
var stage:=""
var tickets:Dictionary={}
var waiting:Array[String]=[]
var held:Array[Resource]=[]
func prepare(port:Dictionary,idx:int):
	var flora=preload("res://art/field/flora.gd")
	var profile=flora.profile(idx,atlas)
	for species in [profile[0],profile[2],profile[7],"coconut-palm"]:
		for suffix in ["","-mid"]:
			var path:String="res://art/field/"+species+suffix+".glb"
			if ResourceLoader.exists(path):request_scene(path)
	for role in CAST:request_scene("res://characters/"+role+".glb")
	for room in port.city.waterfront.values():request_scene(room.spec.scene)
	if port.city.has("district"):
		for building in port.city.district.models.values():request_scene(building.spec.scene)
	else:
		for v in port.city.buildings:
			if str(v[0]).begins_with("house"):
				for suffix in ["","_far"]:request_scene("res://architecture/%02d_%s%s.glb"%[int(port.city.palette),v[0],suffix])
func request_scene(path:String):
	if path not in waiting:waiting.append(path)
func collect(wait_now:=false)->bool:
	for path:String in tickets.keys():
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait_now:continue
		if status!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var res:=ResourceLoader.load_threaded_get(path)
			if res:held.append(res)
		tickets.erase(path)
	if tickets.is_empty() and not waiting.is_empty():
		var path:String=waiting.pop_front()
		if ResourceLoader.load_threaded_request(path,"PackedScene")==OK:tickets[path]=true
		if wait_now:return collect(true)
	return tickets.is_empty() and waiting.is_empty()
func due(part:String)->bool:
	stage=part
	return staged_build and Time.get_ticks_usec()>=deadline
func _exit_tree():
	waiting.clear()
	if not tickets.is_empty():collect(true)
func build(port:Dictionary,idx:int,canopy:Mesh):
	id=idx;plan=port.city;position=Vector3(port.p.x,0,port.p.y);rotation.y=-float(port.angle)
	town_edge = preload("res://art/field/town_edge.gd").for_port(idx,plan)
	var footings=Stonework.new()
	var structure=preload("res://art/quay_masonry.gd").new();var L=float(plan.L);var batches={};var street_furnishings={}
	if idx==0:
		structure.tile_writer=bake_static
		structure.baked_shells=not plan.has("district") and not bake_static and ResourceLoader.exists("res://art/royal/fixed_quays.scn")
		if not structure.baked_shells:structure.royal_finishes()
	if due("build_pier"):await advance
	build_pier(structure,-L-8,-3.1,0,4.6);build_pier(structure,-5.75,-2.25,0,24.4)
	# A continuous level quay with a short way into each of the four working rooms.
	structure.box("stone",Vector3(-L-7.07,-.47,0),Vector3(9.19,3.55,106))
	structure.box("road",Vector3(-L-7.07,1.347,0),Vector3(9.25,.18,106))
	var front:float=-L-2.50
	structure.register_pier(front,-L-8,-3.1,0.,4.6)
	for dock in plan.piers:structure.register_pier(front,dock[0],dock[1],dock[2],dock[3])
	if due("structure.quay_edge"):await advance
	structure.quay_edge(front)
	block_dock(Vector2(-L-6.78,0.),Vector2(9.86,106.))
	for dock in plan.piers:
		if due("pier"):await advance
		build_pier(structure,dock[0],dock[1],dock[2],dock[3])
	if due("if idx<49:berth_merchant"):await advance
	if idx<49:berth_merchant(structure)
	if due("var new_dock=preload"):await advance
	var new_dock=preload("res://data/merchant_piers.json").data.get(str(idx))
	if new_dock:
		if due("build_pier"):await advance
		build_pier(structure,new_dock[0],new_dock[1],new_dock[2],new_dock[3])
	if id==0:
		for dock in plan.piers:
			# Tie the inner tip into dry ground even on a gently falling beach.
			var head=Vector2(dock[0]+.5,dock[2])
			var shore=head
			while ground(shore)<1.18 and head.distance_to(shore)<34.:shore.x-=.5
			add_walkway(structure,shore-Vector2(1,0),head,2.8,maxf(.6,ground(shore))+.12,1.44)
		add_walkway(structure,Vector2(-38.,52.),Vector2(-45.,65.),2.65,1.44,1.44)
		add_walkway(structure,Vector2(-45.,65.),Vector2(-48.,73.),2.65,1.44,1.44)
		for side in [-1.,1.]:
			var end=Vector2(-46.2,side*60.)
			add_quay_ramp(structure,Vector2(-42.05,side*52.3),end,2.70,ground(end)+.04)
	else:
		for side in [-1.,1.]:
			var end=Vector2(-L-8.,side*57.)
			add_quay_ramp(structure,Vector2(-L-8.,side*52.85),end,3.0,ground(end)+.085)
	if due("if plan.has"):await advance
	if plan.has("district"):await preload("res://world/district.gd").install(self,structure)
	if idx==0 and not plan.has("district") and not structure.baked_shells:
		for road in plan.roads:
			royal_lane(structure,road[3],float(road[1]),"road" if int(road[2]) in [0,2] else "sand")
	bounds=Rect2(Vector2(-L-64,-80),Vector2(68,160))
	for v in plan.buildings:
		if due("var nm:String=v[0];var entry=Vector2"):await advance
		var nm:String=v[0];var entry=Vector2(v[1],v[2]);var angle=float(v[3]);var basis=Basis(Vector3.UP,-angle).scaled_local(Vector3(v[4],v[6],v[5]))
		var tr=Transform3D(basis,position3(entry,v[7]));var center=Vector2(v[10],v[11]);bounds=bounds.expand(center)
		if plan.waterfront.has(nm):
			waterfront.add(self,nm,structure);continue
		if plan.has("district"):continue
		if not nm.begins_with("house"):foundation(footings,tr,nm)
		if nm.begins_with("house"):
			var sill:=ground(entry)
			if absf(tr.origin.y-sill)>.16 or absf(tr.origin.y-ground(center))>.24:
				tr.origin.y=minf(sill,ground(center)+.09)+.035
			foundation(footings,tr,nm)
			var grid=Vector2i((entry/34.).floor());var key="%s:%s"%[nm,grid]
			if not batches.has(key):batches[key]=[nm,[]]
			batches[key][1].append(tr);occupy(center,Vector2(v[8]-.60,v[9]-.50),angle)
			var seed_value=posmod(roundi(entry.x*19+entry.y*31),181)
			if seed_value%5 in [0,1,2]:
				var kind=seed_value%5 if seed_value<15 else posmod(seed_value/3+id,5)
				var furniture_key="%d/%s"%[kind,grid]
				if not street_furnishings.has(furniture_key):street_furnishings[furniture_key]=[kind,[]]
				var side=1 if seed_value%2 else -1
				var loc=entry+Vector2(side*v[8]*.28,1.18 if kind==1 else .76).rotated(angle)
				occupy(loc,Vector2(1.75,.57),angle)
				street_furnishings[furniture_key][1].append(Transform3D(Basis(Vector3.UP,-angle),position3(loc,ground(loc)-.015)))
		else:
			var obj=MeshInstance3D.new();obj.mesh=mesh_for(nm);obj.transform=tr;add_child(obj)
			if nm=="shop":preload("res://art/provision_crockery.gd").furnish(self,tr)
			mount_service_sign(nm,tr,structure.mats["signpaint"])
			floor_levels[nm]=float(v[7])+.18
			if id==0:
				obj.visibility_range_begin=32.
				var detail=load("res://art/royal/"+nm+".glb").instantiate()
				var part=detail if detail is MeshInstance3D else detail.find_children("*","MeshInstance3D",true,false)[0]
				if nm=="shop":part.mesh=preload("res://art/provision_crockery.gd").shop_shell(part.mesh,true)
				var skin=ShaderMaterial.new();skin.shader=preload("res://shaders/royal_interior.gdshader")
				skin.set_shader_parameter("palette",part.mesh.surface_get_material(0).albedo_texture)
				skin.set_shader_parameter("wood",preload("res://art/surfaces/brown_planks_03_diff_1k.jpg"))
				skin.set_shader_parameter("plaster",preload("res://art/surfaces/plastered_wall_02_diff_1k.jpg"))
				skin.set_shader_parameter("stone",preload("res://assets/stone.jpg"))
				skin.set_shader_parameter("cloth",preload("res://assets/sailcloth.jpg"))
				part.material_override=skin;part.visibility_range_end=32.
				add_child(detail);detail.transform=tr
				# Both distance ranges are measured at their identical mesh centres.
				var caption={"office":"SHIPPING OFFICE","receiving":"RECEIVING A","shop":"PROVISIONS","yard":"SHIPWRIGHT"}[nm]
				var bracket=tr.origin+Vector3(0,2.48,0)
				var board=bracket+Vector3(1.0,0.,v[8]*.29)
				# The painted name is already on the facade; this blade faces traffic along the quay.
				structure.box("signpaint",board,Vector3(1.53,.36,.12))
				for dx in [-.57,.57]:structure.rod("iron",board+Vector3(dx,.16,0),board+Vector3(dx,.51,0),.030)
				structure.rod("wood",board+Vector3(-1.21,.50,0),board+Vector3(.88,.50,0),.084)
				structure.rod("iron",board+Vector3(-.95,.08,0),board+Vector3(.33,.48,0),.037)
				for side in [-1.,1.]:
					label_at(caption,board+Vector3(0,0,side*.068),PI if side<0 else 0.,true)
					var placard=signs.back();placard.pixel_size=.0031 if caption.length()>10 else .0038


			if nm=="shop":
				structure.porch(tr.origin,Basis(Vector3.UP,-angle),minf(v[8]*.80,8.2),nm=="shop")
			if nm=="receiving":structure.loading_gear(tr.origin+Basis(Vector3.UP,-angle)*Vector3(-v[8]*.32,0,.02),Basis(Vector3.UP,-angle))
			var room=plan.rooms[nm];var w=float(room[0]);var dep=float(room[1]);var door=2.60 if nm=="receiving" else 1.52
			for s in [-1,1]:
				occupy(entry+Vector2(s*(door+w)*.25,-.10).rotated(angle),Vector2((w-door)*.5,.24),angle)
				occupy(entry+Vector2(s*(w/2-.10),-dep/2).rotated(angle),Vector2(.22,dep),angle)
			occupy(entry+Vector2(0,-dep+.12).rotated(angle),Vector2(w,.25),angle)
			if nm=="office" or nm=="shop":
				var back=dep-4.18 if nm=="office" else dep*.58
				occupy(entry+Vector2(0,-back).rotated(angle),Vector2(w*.44,.69),angle)
			if nm in ["office","shop","yard"]:
				var role={"office":"clerk","shop":"merchantwoman","yard":"chandler"}[nm]
				var staff=Vector2(.15,-dep+3.56) if nm=="office" else Vector2(w*.16,-dep*.58-.68) if nm=="shop" else Vector2(-w*.10,-dep*.66)
				var point=entry+staff.rotated(angle)
				actor(role,{"office":"ledger","shop":"counter","yard":"twine"}[nm],position3(point,float(v[7])+.07),-angle,idx*.63+float(v[2])*.09)
	for group in batches.values():
		if due("instanced"):await advance
		instanced(mesh_for(group[0]),group[1],0,132)
		if due("instanced"):await advance
		instanced(mesh_for(group[0]+"_far"),group[1],132,1750)
	var props={}
	for group in street_furnishings.values():
		var k=int(group[0])
		if not props.has(k):props[k]=Stonework.new().frontage(k)
		if due("instanced"):await advance
		instanced(props[k],group[1],0,115)
	for m in plan.markers:
		if due("var kind:String=m[1];var pos=Vector2"):await advance
		var kind:String=m[1];var pos=Vector2(m[2],m[3]);var y=ground(pos);var anchor=position3(pos,maxf(1.2,y));var size=float(m[5])
		if kind=="signature":
			var station=preload("res://environment/bell_tower.gd").new()
			add_child(station);station.position=position3(pos,y)
			station.construct(id);bell_tower=station
			occupy(pos,Vector2(14.,26.),0.)
			occupy(pos+Vector2(0.,14.),Vector2(5.5,7.),0.)
		elif kind=="fort":
			structure.stockade(anchor,size,idx,m[0],self)
			if idx!=0:occupy(pos,Vector2.ONE*size*1.35,0)
		elif kind=="church" or kind=="civic":
			structure.meeting(anchor,kind=="civic",idx);occupy(pos,Vector2(12.2,19.2) if kind=="civic" else (Vector2(8.8,17.2) if idx==0 else Vector2(8.6,15.2)),0)
		elif kind in ["yard","market"]:structure.yard(anchor,idx)
		elif kind=="gate":
			for side in [-1,1]:structure.box("stone",anchor+Vector3(side*3.,2.4,0),Vector3(2,4.8,3))
			structure.box("cream",anchor+Vector3.UP*4.8,Vector3(8,1.5,3.4))
		else:
			structure.box("green" if kind=="green" else "road",anchor+Vector3.UP*.04,Vector3(size*1.7,.14,size*1.4))
			if kind=="plaza":
				structure.box("stone",anchor+Vector3.UP*.45,Vector3(2.5,.9,2.5));structure.rod("wood",anchor,anchor+Vector3.UP*6.6,.16)
		if pos.length()<1300:bounds=bounds.expand(pos)
	if due("var sg=Vector3"):await advance
	var sg=Vector3(-L-4.7,1.42,-5.2);structure.box("wood",sg+Vector3.UP*1.68,Vector3(.16,.66,4.0))
	for t in [-1,1]:structure.box("wood",sg+Vector3(0,.78,t*1.59),Vector3(.16,1.6,.16))
	label_at(port.name.to_upper(),sg+Vector3(.09,1.69,0),PI/2,true)
	# Fixed cargo-handling gear leaves the strip between gangway and shop doors clear.
	var shore_side=-L-3.95
	if due("structure.crane"):await advance
	structure.crane(Vector3(shore_side,1.42,32 if idx%2==0 else -32),idx)
	for z in [-44.,-24.,10.,43.]:
		var point=Vector3(shore_side,1.42,z)
		if due("structure.bollard"):await advance
		structure.bollard(point)
		structure.coil(point+Vector3(0,.035,1.2),.48)
	for z in [-35.,25.,46.]:
		if due("var center=Vector3"):await advance
		var center=Vector3(-L-9.65,1.42,z)
		var cart=model("handcart",center) if z==25 else model("wooden_crate_01",center)
		cart.rotation.y=.3+sin(z+idx)*.25;cart.scale=Vector3.ONE*(.77 if z==25 else .93)
		if z!=25:
			for off in [Vector3(0,0,1.12),Vector3(.42,0,2.07)]:
				model("cask",center+off).scale=Vector3.ONE*.78
	if due("structure.flush"):await advance
	await flush_stages(structure)
	if due("footings.flush"):await advance
	await flush_stages(footings)
	if due("var garden_trees=[] if id in [0,1] or plan.has"):await advance
	var garden_trees=[] if id in [0,1] or plan.has("district") else quayside_gardens(L)
	if id==1:
		var flora=preload("res://art/field/flora.gd")
		var trees=JSON.parse_string(FileAccess.get_file_as_string("res://data/passage_plants.json")).trunks
		for t in trees:
			var tree := Vector2(t[0],t[1])
			if not town_edge.scenery(tree) and town_edge.clear_of_frontages(tree,flora.footprint(flora.CHANNEL[int(t[3])],t[4]*preload("res://art/passage/landscape.gd").STATURE[int(t[3])])):occupy(tree,Vector2.ONE*t[2],0.)
	if id==0 and not plan.has("district"):
		planting=preload("res://art/royal/planting.gd").new();add_child(planting);planting.initialize(self)
	if id!=1:
		if due("preload"):await advance
		await preload("res://art/field/flora.gd").town(self,plan.trees+garden_trees)
	if due("if id>1:preload"):await advance
	if id>1:await preload("res://art/field/flora.gd").yards(self)
	# Work the wharf in pairs on either side of Receiving. Keep the crossing
	# from the warehouse to the pier free throughout each walker's route.
	var receiving_z:=float(plan.services.receiving[1])
	for i in 6:
		if due("var sign_z:float=-1. if i<3 else 1."):await advance
		var sign_z:float=-1. if i<3 else 1.
		var near_z:=clampf(receiving_z+sign_z*6.,-46.,46.)
		var far_z:=clampf(near_z+sign_z*(15.+(i%3)*3.),-48.,48.)
		if absf(far_z-near_z)<5.:
			near_z=clampf(receiving_z-sign_z*7.,-46.,46.)
			far_z=clampf(near_z-sign_z*(16.+i),-48.,48.)
		var where:=Vector3(-L-5.0-float(i%3)*1.35,1.44,(near_z+far_z)*.5)
		var worker:String=CAST[(i+idx)%4]
		var walker=actor(worker,"carry" if worker=="porter" else "walk",where,0.,.3+i*1.47+idx*.4)
		walker.travel_span=absf(far_z-near_z)
		walker.dwell=5.+(i%3)*3.
		walker.ground_follow=true
	for road in plan.roads:
		for point in road[3]:bounds=bounds.expand(Vector2(point[0],point[1]))
	bounds=bounds.grow(52)
	if due("place_town_walkers"):await advance
	place_town_walkers()
	if due("place_lamps"):await advance
	place_lamps()

	completed=true

func pier_post(base: Vector3, angle: float, style: String) -> OmniLight3D:
	var lamp: OmniLight3D = lamps.fixture(base,angle,"post",style)
	lamp.omni_range = 8.0
	occupy(Vector2(base.x,base.z),Vector2(.19,.20),0.)
	return lamp

func berth_lamps(end_x: float, z: float, width: float, style: String):
	var pair := []
	var corners := []
	for side: float in [-1.0,1.0]:
		var edge := z+side*width*.5
		var post := Vector3(end_x-.78,1.4425,edge-side*.38)
		pair.append(pier_post(post,side*PI*.5,style))
		corners.append(Vector3(end_x,1.4425,edge))
	lamps.berths.append({"lights":pair,"corners":corners})

func light_approach(start_x: float, end_x: float, z: float, width: float, style: String):
	# Space fixtures along the shoulders so the middle stays free for freight.
	var length := end_x-start_x
	var count := maxi(0,ceili(length/7.5)-1)
	for i in count:
		var x := lerpf(start_x,end_x,float(i+1)/(count+1))
		var side := -1.0 if i%2==0 else 1.0
		pier_post(Vector3(x,1.4425,z+side*(width*.5-.3)),side*PI*.5,style)

func place_lamps():
	lamps.use_working_light()
	var style:=""
	if id in [3,4,8,9,10]:style="spanish"
	if id in [5,16]:style="french"
	if id in [7,14]:style="dutch"
	var extra=preload("res://data/merchant_piers.json").data.get(str(id))
	if extra:
		berth_lamps(extra[1],extra[2],extra[3],style)
		light_approach(extra[0],extra[1],extra[2],extra[3],style)
	berth_lamps(-2.25,0.,24.4,style)
	light_approach(-float(plan.L)-8.,-3.1,0.,4.6,style)
	for dock in plan.piers:
		berth_lamps(dock[1],dock[2],dock[3],style)
		light_approach(dock[0],dock[1],dock[2],dock[3],style)
	for v in plan.buildings:
		var key:String=v[0]
		if plan.waterfront.has(key):continue
		if key not in ["office","receiving","shop","yard"]:continue
		# Small landings have a warehouse light and one private lamp by the office.
		if key=="yard" or key=="shop" and id in [1,2,5,6,12]:continue
		var wall:=Vector3(v[1]-.06,float(v[7])+.40,float(v[2])+float(v[8])*.32)
		lamps.fixture(wall,0.,"wall",style)
		if key=="office" or key=="shop":
			var inside:=Vector3(v[1]-.16,float(v[7])+.33,float(v[2])-float(v[8])*.34)
			lamps.fixture(inside,PI,"wall",style)

func place_town_walkers():
	var goal=clampi(ceili(plan.buildings.size()/135.),2,6)
	var count=0;var stations:Array[Vector2]=[]
	for lane in plan.roads:
		var pts=lane[3]
		if pts.size()<8:continue
		for j in range(3,pts.size()-3,5):
			var center=Vector2(pts[j][0],pts[j][1])
			if center.x>-float(plan.L)-23 or center.length()>440:continue
			var spaced=true
			for prior in stations:
				if prior.distance_to(center)<32:spaced=false;break
			if not spaced:continue
			var dir=(Vector2(pts[j+2][0],pts[j+2][1])-Vector2(pts[j-2][0],pts[j-2][1])).normalized()
			var clear=true
			for sample in range(-10,11):
				if not accessible(center+dir*sample*.53):clear=false;break
			if not clear:continue
			var role=CAST[posmod(count+id+2,4)]
			var walker=actor(role,"walk",position3(center,floor_at(center)),atan2(dir.x,dir.y),count*1.73+id*.3+9.1)
			walker.ground_follow=true;stations.append(center);count+=1
			if count>=goal:return
func person_blocks(p:Vector2,previous:Vector2)->bool:
	for resident in people:
		var center=Vector2(resident.position.x,resident.position.z)
		var distance=center.distance_squared_to(p)
		if distance<.25 and distance<=center.distance_squared_to(previous):return true
	return false
func on_pier(p:Vector2)->bool:
	if Rect2(-plan.L-10,-2.39,plan.L+7.1,4.78).has_point(p) or Rect2(-5.76,-12.3,3.55,24.6).has_point(p):return true
	var extra=preload("res://data/merchant_piers.json").data.get(str(id))
	if extra and Rect2(extra[0],extra[2]-extra[3]*.5,extra[1]-extra[0],extra[3]).has_point(p):return true
	for d in plan.piers:
		if Rect2(d[0],d[2]-d[3]/2.,d[1]-d[0],d[3]).has_point(p):return true
	return false
func on_apron(p:Vector2)->bool:return p.x>=-plan.L-11.7 and p.x<=-plan.L-2.45 and absf(p.y)<53.1
func room_at(p:Vector2)->String:
	for key in plan.waterfront:
		if waterfront.inside(plan.waterfront[key],p):return key
	for key in plan.rooms:
		if plan.waterfront.has(key):continue
		var door:=service(key)+Vector2(1.15,0)
		var room:Array=plan.rooms[key]
		if p.x<door.x+.15 and p.x>door.x-room[1] and absf(p.y-door.y)<float(room[0])*.50:return key
	return ""

func floor_at(p:Vector2)->float:
	var wh=walkway_height(p)
	if is_finite(wh):return wh
	if on_pier(p) or on_apron(p):return 1.44
	for building in plan.waterfront.values():
		if not building.has("yaw") and (building.shape as Rect2).has_point(p):return float(building.floor)
	var room:=room_at(p)
	if room!="":return float(floor_levels[room])
	return maxf(.25,ground(p))+.08
func accessible(p:Vector2)->bool:
	if not waterfront.clear(self,p):return false
	if on_pier(p) or is_finite(walkway_height(p)):return true
	if town_edge.inland(p):return false
	if not bounds.has_point(p) or (not on_apron(p) and ground(p)<.36):return false
	for hit in blockers.get(Vector2i((p/24.).floor()),[]):
		var offset=(p-Vector2(hit[0])).rotated(-float(hit[2])).abs()
		if offset.x<hit[1].x+.16 and offset.y<hit[1].y+.16:return false
	return true
# A career from an older build may have been saved beyond the inland edge.
func recover_inland_foot(p: Vector2) -> Vector2:
	if accessible(p):return p
	if not town_edge.inland(p):
		for d in range(1,24):
			for j in 12:
				var alt=p+Vector2.from_angle(j*TAU/12.)*d*.5
				if accessible(alt):return alt
		return PIER
	var edge_x: float = town_edge.limit_at(p.y)+0.5
	for step in range(70):
		for offset in [0.,2.,-2.,5.,-5.]:
			var candidate := Vector2(edge_x+step*0.5, p.y+offset)
			if accessible(candidate): return candidate
	return PIER

var civil_hour:=12.
var grid_progress:=0
var grid_ready:=false
var footpaths:AStarGrid2D
const STEP:=3.
func walking_route(from:Vector2,to:Vector2)->PackedVector2Array:
	if footpaths==null:
		footpaths=AStarGrid2D.new()
		var rect:=Rect2(Vector2(-float(plan.L)-145.,-105.),Vector2(150.,210.))
		for room in plan.waterfront.values():rect=rect.expand(room.front)
		rect=rect.grow(12.)
		footpaths.region=Rect2i(Vector2i((rect.position/STEP).floor()),Vector2i((rect.size/STEP).ceil()))
		footpaths.cell_size=Vector2.ONE*STEP
		footpaths.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		footpaths.update()
	if not grid_ready:return PackedVector2Array()
	var ends:Array[Vector2i]=[]
	for point in [from,to]:
		var best:=INF;var nearest:=Vector2i.ZERO
		var middle:=Vector2i((Vector2(point)/STEP).round())
		for x in range(-3,4):
			for y in range(-3,4):
				var cell:=middle+Vector2i(x,y)
				if not footpaths.is_in_boundsv(cell) or footpaths.is_point_solid(cell):continue
				var d:=Vector2(point).distance_squared_to(Vector2(cell)*STEP)
				if d<best:best=d;nearest=cell
		if best==INF:return PackedVector2Array()
		ends.append(nearest)
	return footpaths.get_point_path(ends[0],ends[1])

func survey_streets():
	if footpaths==null or grid_ready:return
	var region:=footpaths.region
	var until:=Time.get_ticks_usec()+500
	while grid_progress<region.size.x*region.size.y:
		var cell:=region.position+Vector2i(grid_progress%region.size.x,grid_progress/region.size.x)
		if not accessible(Vector2(cell)*STEP):footpaths.set_point_solid(cell)
		grid_progress+=1
		if Time.get_ticks_usec()>=until:return
	grid_ready=true
func animate(t:float,viewer:Vector3):
	survey_streets()
	for resident in people:resident.update_actor(t,viewer)
	if planting!=null:
		var eye=to_local(viewer)
		planting.stream(Vector2(eye.x,eye.z))
func show_loads(bookings:Array,port:int,goods:Dictionary,ports:Array,packages:Dictionary={},stow=null,selected:=-1):
	for child in loads.get_children():loads.remove_child(child);child.queue_free()
	var slot=0
	var display_order:=bookings.duplicate()
	display_order.sort_custom(func(a,b):return a.id==selected and b.id!=selected)
	for lot in display_order:
		if int(lot.origin)!=port or int(lot.staged)<1:continue
		var cask=goods.get(lot.good,["Barrel" if lot.good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0]=="Barrel"
		var waiting:Array=packages.values().filter(func(item):return item.lot==lot.id and item.where=="staged")
		for j in mini(lot.staged,20-slot):
			var pkg:Dictionary=waiting[j] if j<waiting.size() else {}
			if not pkg.is_empty():cask=pkg.kind=="Barrel"
			var base=waterfront.staged(self,slot)
			var obj:Node3D
			if stow and not pkg.is_empty():
				obj=stow.geometry(pkg)
				loads.add_child(obj)
				obj.position=base+Vector3.UP*stow.size_of(pkg).y*.5
			else:
				obj=model("cask" if cask else "wooden_crate_01",base,loads)
				obj.scale=Vector3.ONE*(.92 if cask else .79)
			slot+=1
			obj.set_meta("shipment",int(lot.id))
			obj.set_meta("package",pkg.get("uid",""))
			var tag=Label3D.new();tag.font=label_font;tag.font_size=38;tag.pixel_size=.0029;tag.outline_size=2;tag.modulate=Color("#f2e0b1")
			tag.text=("◆  "+str(lot.good).to_upper()+"\n"+("PRIVATE" if lot.private else str(ports[lot.dest].name).to_upper())+" · "+str(pkg.get("lb",65))+" LB");tag.position=Vector3(stow.size_of(pkg).x*.5+.012,.02,0) if stow and not pkg.is_empty() else Vector3(.34,.50,0);tag.rotation.y=PI/2;obj.add_child(tag)

func observed_package(origin:Vector3,forward:Vector3)->int:
	var obj=look_at_package(origin,forward)
	return int(obj.get_meta("shipment",-1)) if obj else -1

func look_at_package(origin:Vector3,forward:Vector3):
	var nearest=null;var best=3.25
	for package in loads.get_children():
		var offset=package.global_position-origin
		var distance=offset.length()
		if distance<best and offset.normalized().dot(forward)>.975:
			nearest=package;best=distance
	return nearest

func berth_merchant(structure):
	# Look for a working side pier with enough surveyed depth on either side.
	for pier in plan.piers:
		if float(pier[1])-float(pier[0])<17.:continue
		for side in [1.,-1.]:
			var z=float(pier[2])+side*(float(pier[3])*.5+3.72)
			for offset in [-2.,1.5,5.]:
				var center=Vector2(float(pier[1])+offset,z)
				var clear=true
				for x in [-11.8,-9.,-6.,-3.,0.,3.,6.,9.,11.8]:
					for dz in [-3.5,0.,3.5]:
						if ground(center+Vector2(x,dz))> -2.55:clear=false
				if not clear or center.length()<40.:continue
				var ship=preload("res://art/merchant/merchant_structure.glb").instantiate()
				add_child(ship);ship.position=Vector3(center.x,0,center.y)
				ship.rotation.y=-PI*.5
				ship.name="BerthedMerchant"
				moored_hull=Rect2(center-Vector2(11.8,3.35),Vector2(23.6,6.7))
				block_dock(moored_hull.get_center(),moored_hull.size)
				var rig=Stonework.new()
				for mast in [[-6.,19.],[.6,22.]]:
					for level in 2:
						var y=2.9+float(mast[1])*(.54+.28*level)
						var half=5.82-level*1.06
						rig.rod("wood",Vector3(-half,y,mast[0]),Vector3(half,y,mast[0]),.19)
						for section in 12:
							var a=lerpf(-half,half,section/12.)
							var b=lerpf(-half,half,(section+1)/12.)
							var sag=.11+.11*sin(section*1.72)
							var mid=Vector3((a+b)*.5,y-.27-sag,mast[0]+.03)
							rig.rod("linen",Vector3(a,y-.21,mast[0]),mid,.31)
							rig.rod("linen",mid,Vector3(b,y-.21,mast[0]),.31)
							rig.rod("tar",Vector3(a,y+.078,mast[0]-.16),Vector3(a,y-.31,mast[0]+.15),.041)
				rig.flush(ship)
				if id==0:
					var bx=clampf(center.x-4.4,pier[0]+2.,pier[1]-.85)
					add_walkway(structure,Vector2(bx,pier[2]),Vector2(bx+1.25,center.y-side*2.05),1.32,1.44,2.20)
				for along in [-9.,7.]:
					var deck=Vector3(center.x+along,2.32,center.y-side*2.8)
					var post=Vector3(clampf(deck.x-5.,pier[0]+1.,pier[1]-.9),1.93,pier[2]+side*(float(pier[3])*.5-.22))
					structure.bollard(post-Vector3.UP*.51)
					var last=deck
					for segment in range(1,8):
						var t=segment/7.
						var point=deck.lerp(post,t)-Vector3.UP*.40*sin(PI*t)
						structure.rod("tar",last,point,.063);last=point
				return

func quayside_gardens(length:float)->Array:
	var rng=RandomNumberGenerator.new();rng.seed=9323+id*2953
	var trees=[];var roots:Array[Vector2]=[]
	var streets=[]
	for rd in plan.roads:
		for j in range(1,rd[3].size()):
			var a=Vector2(rd[3][j-1][0],rd[3][j-1][1]);var b=Vector2(rd[3][j][0],rd[3][j][1])
			var rect=Rect2(a,Vector2.ZERO).expand(b).grow(rd[1]*.5+.8)
			if rect.intersects(Rect2(-length-98.,-112.,96.,224.)):streets.append([a,b,rd[1]*.5+.72,rect])
	for attempt in 550:
		var pos=Vector2(-length-rng.randf_range(12.,94.),rng.randf_range(-105.,105.))
		var clear=ground(pos)>.64
		for house in plan.buildings:
			if not clear:break
			if absf(pos.x-house[10])>23. or absf(pos.y-house[11])>23.:continue
			var local=(pos-Vector2(house[1],house[2])).rotated(-float(house[3]))
			if absf(local.x)<house[8]*.52+2.1 and local.y<2.5 and local.y> -house[9]-2.1:clear=false
		for lane in streets:
			if clear and lane[3].has_point(pos) and pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,lane[0],lane[1]))<lane[2]:clear=false
		for prior in roots:
			if pos.distance_squared_to(prior)<95.:clear=false;break
		if clear:
			trees.append([pos.x,pos.y,ground(pos)-.05,rng.randf_range(.86,1.22),rng.randf()*TAU,true])
			roots.append(pos)

		if roots.size()==17:break
	return trees

func foundation(build,tr:Transform3D,kind:String):
	# Measure actual sill and porch geometry of this port's architectural kit.
	# Mesh origins sit on the entry, not the footprint centre.
	if not foot_bounds.has(kind):
		var mesh:=mesh_for(kind)
		var bounds_local:=AABB()
		for i in mesh.get_surface_count():
			var verts:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in verts:
				if v.y<.52:bounds_local=bounds_local.expand(v)
		foot_bounds[kind]=bounds_local
	var bounds_local:AABB=foot_bounds[kind]
	var sz:=bounds_local.size*tr.basis.get_scale()
	var middle:=tr*bounds_local.get_center()
	var top:=tr.origin.y+.055
	var base:=top-.28
	for i in 5:
		for j in 5:
			var q:=tr*(bounds_local.position+bounds_local.size*Vector3(i*.25,0,j*.25))
			base=minf(base,ground(Vector2(q.x,q.z))-.55)
	middle.y=(base+top)*.5
	sz.y=top-base
	build.box("stone",middle,sz,tr.basis.orthonormalized().get_euler().y)
	plinths.append([tr,bounds_local,base,top])

func royal_lane(build,pts,width:float,material:String):
	for i in range(1,pts.size()):
		var a=Vector2(pts[i-1][0],pts[i-1][1]);var b=Vector2(pts[i][0],pts[i][1])
		var direction=(b-a).normalized();var side=direction.orthogonal()*width*.5
		var count=maxi(1,ceili(a.distance_to(b)/1.8))
		for j in count:
			var start=a.lerp(b,j/float(count));var end=a.lerp(b,(j+1.)/count)
			for cross_idx in 3:
				var v=start+side*(-1.+2.*cross_idx/3.);var p=v+side*(2./3.);var u=end+(v-start);var q=u+(p-v)
				var points=[v,u,q,p];var vertices=[]
				for pt in points:
					var h=ground(pt)
					if h<.39:break
					vertices.append(position3(pt,h+.022))
				if vertices.size()==4:build.face(material,vertices[0],vertices[1],vertices[2],vertices[3])

func add_walkway(build,a:Vector2,b:Vector2,width:float,ha:float,hb:float):
	boardwalks.append([a,b,width,ha,hb])
	block_dock((a+b)*.5,Vector2(a.distance_to(b),width),(b-a).angle())
	var side=(b-a).normalized().orthogonal()*width*.5
	var count=ceili(a.distance_to(b)/.25)
	for i in count:
		var p=a.lerp(b,i/float(count));var q=a.lerp(b,(i+.975)/count)
		var y=lerpf(ha,hb,i/float(count));var yy=lerpf(ha,hb,(i+.975)/count)
		build.face("walking_plank",position3(p-side,y),position3(q-side,yy),position3(q+side,yy),position3(p+side,y))
	for sign_side in [-1,1]:
		var start=position3(a+side*.88*sign_side,ha-.14);var end=position3(b+side*.88*sign_side,hb-.14)
		build.rod("wood",start,end,.20)
		for i in range(0,count,12):
			var at=start.lerp(end,i/float(count));build.rod("wood",at,Vector3(at.x,minf(ground(Vector2(at.x,at.z))-.5,at.y-.4),at.z),.19)

func add_quay_ramp(build,a:Vector2,b:Vector2,width:float,landing:float):
	boardwalks.append([a,b,width,1.444,landing])
	block_dock((a+b)*.5,Vector2(a.distance_to(b),width),(b-a).angle())
	if build.baked_shells:return
	var wing=(b-a).normalized().orthogonal()*width*.5
	for j in 9:
		var u=j/9.;var v=(j+1.)/9.
		var p=a.lerp(b,u);var q=a.lerp(b,v)
		var c=position3(p-wing,lerpf(1.444,landing,u));var d=position3(q-wing,lerpf(1.444,landing,v))
		var e=position3(q+wing,d.y);var f=position3(p+wing,c.y)
		build.face("road",c,d,e,f)
		for edge in [[c,d],[f,e]]:
			var l:Vector3=edge[0];var r:Vector3=edge[1]
			var low_l=ground(Vector2(l.x,l.z))-.38;var low_r=ground(Vector2(r.x,r.z))-.38
			build.face("stone",r,l,Vector3(l.x,low_l,l.z),Vector3(r.x,low_r,r.z))

func walkway_height(p:Vector2)->float:
	for walk in boardwalks:
		var a:Vector2=walk[0];var b:Vector2=walk[1]
		var t=(p-a).dot(b-a)/a.distance_squared_to(b)
		if t>=-.012 and t<=1.012 and p.distance_squared_to(a.lerp(b,t))<=pow(walk[2]*.5,2):return lerpf(walk[3],walk[4],clampf(t,0.,1.))
	return NAN

func flush_stages(structure):
	if not staged_build or structure.baked_shells or structure.tile_writer:
		structure.flush(self)
		return
	var all_surfaces:Dictionary=structure.surfaces
	for key in all_surfaces:
		if due("quayside surface"):await advance
		structure.surfaces={key:all_surfaces[key]}
		structure.flush(self)
