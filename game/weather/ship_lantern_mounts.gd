extends RefCounted

const Lantern = preload("res://weather/lanterns.gd")
const REACH = 2.8
# Measured on the inboard face of the ketch's starboard aft rail.
const KETCH_RAIL = Vector3(1.5052, 2.15, 5.7)
const TIMBERS = ["shell","strake","hull","keel","stem","counter","mast","rail","gunwale","bulwark","deck","frame","bulkhead","ceiling","floor","sole","cabin","joinery","thwart","breasthook","coaming","bitt","hatch carling","freight rack","freightrack","stern gallery"]
var game
var mounted := {}
var preview:Node3D
var selected := -1
var surfaces:Array[MeshInstance3D] = []
var triangles := {}
var proposal := {}
var iron := StandardMaterial3D.new()

func _init():
	iron.albedo_color=Color("#403a32")
	iron.metallic=.68
	iron.roughness=.75

func fit(voyage):
	game=voyage
	cancel()
	mounted.clear()
	var gear:Dictionary=game.econ.gear
	if game.vessel.ketch and not gear.ketch_lantern_received:
		var lamp=game.econ.new_lantern()
		lamp.merge({"hull":2,"anchor":KETCH_RAIL,"normal":Vector3.LEFT,"facing":Vector3.LEFT,"inside":false,"wax":gear.wax,"lit":gear.lit},true)
		gear.lamps.append(lamp)
		gear.ketch_lantern_received=true
		gear["wide_ketch_mounts"]=true
		gear.lit=false
	if game.vessel.ketch and not gear.get("wide_ketch_mounts",false):
		for old in gear.lamps:
			if old.hull==2 and old.has("anchor"):
				old.anchor.x=game.vessel.ketch.Beam.outward(old.anchor.x)
		gear["wide_ketch_mounts"]=true
	for i in gear.lamps.size():
		var item:Dictionary=gear.lamps[i]
		if item.hull==game.econ.hull:
			mounted[i]=install(item)

func free_to_mount()->bool:
	return game.active and not game.ashore and not game.helm and game.station=="" and game.passage.route==game.passage.FREE and game.econ.carry_id=="" and not game.angling.equipped

func begin(index:int)->bool:
	if not free_to_mount() or index<0 or index>=game.econ.gear.lamps.size() or game.econ.gear.lamps[index].hull!=-1:return false
	cancel()
	selected=index
	for mesh:MeshInstance3D in game.vessel.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and mesh.is_visible_in_tree() and mesh.layers & game.eye.cull_mask:
			surfaces.append(mesh)
	return true

func cancel():
	if is_instance_valid(preview):preview.queue_free()
	preview=null
	selected=-1
	surfaces.clear()
	triangles.clear()
	proposal.clear()

func timber(mesh:MeshInstance3D)->bool:
	var label:=String(mesh.name).to_lower()
	for word in ["lantern","carving","leaf","cover","yard","boom","rigging","locker and tools"]:
		if word in label:return false
	for word in TIMBERS:
		if word in label:return true
	return false

func hit(from:Vector3,to:Vector3)->Dictionary:
	var best_distance:=from.distance_squared_to(to)+.001
	var best:Dictionary={}
	for part in surfaces:
		if not is_instance_valid(part) or not part.is_visible_in_tree():continue
		var start:=part.to_local(from)
		var end:=part.to_local(to)
		if part.get_aabb().grow(.001).intersects_segment(start,end)==null:continue
		var resource:=part.mesh
		if not triangles.has(resource):triangles[resource]=resource.generate_triangle_mesh()
		var mesh:TriangleMesh=triangles[resource]
		if not mesh:continue
		var result:=mesh.intersect_segment(start,end)
		if result.is_empty():continue
		var world:=part.to_global(result.position)
		var distance:=world.distance_squared_to(from)
		if distance>=best_distance:continue
		best_distance=distance
		var normal:Vector3=(part.global_basis.inverse().transposed()*result.normal).normalized()
		if normal.dot(to-from)>0.:normal=-normal
		best={"part":part,"world":world,"normal":normal}
	return best

func offset(item:Dictionary)->Vector3:
	var n:Vector3=item.normal
	if n.y>.68:return Vector3.UP*.59+item.facing*.21
	if n.y<-.68:return Vector3.DOWN*.53
	return Vector3(n.x,0,n.z).normalized()*.26+Vector3.DOWN*.23

func aim()->Dictionary:
	var eye:Camera3D=game.eye
	var result:=hit(eye.global_position,eye.global_position-eye.global_basis.z*REACH)
	if result.is_empty() or not timber(result.part):return {}
	var anchor:Vector3=game.vessel.to_local(result.world)
	var n:Vector3=(game.vessel.global_basis.inverse()*result.normal).normalized()
	var facing:Vector3=game.vessel.to_local(eye.global_position)-anchor
	facing.y=0
	facing=facing.normalized() if facing.length_squared()>.001 else Vector3.FORWARD
	var item:={"anchor":anchor,"normal":n,"facing":facing,"inside":game.interior.is_ancestor_of(result.part)}
	var wick:Vector3=anchor+offset(item)
	for fixture in mounted.values():
		if game.vessel.to_local(fixture.lights[0].global_position).distance_squared_to(wick)<.23:return {}
	# Test the body against nearby wood, especially under low shelves and against corners.
	var center:Vector3=game.vessel.to_global(wick+Vector3.UP*.09)
	for side in [Vector3.UP*.23,Vector3.DOWN*.25,Vector3.RIGHT*.13,Vector3.LEFT*.13,Vector3.FORWARD*.13,Vector3.BACK*.13]:
		if not hit(center,center+game.vessel.global_basis*side).is_empty():return {}
	return item

func rod(parent:Node3D,a:Vector3,b:Vector3,r:float):
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r;mesh.bottom_radius=r;mesh.radial_segments=8;mesh.rings=0;mesh.height=a.distance_to(b)
	var part:=MeshInstance3D.new()
	part.mesh=mesh;part.material_override=iron
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	part.position=(a+b)*.5
	parent.add_child(part)

func install(item:Dictionary)->Node3D:
	var fixture:=Lantern.new()
	var parent:Node3D=game.interior if item.inside else game.vessel
	parent.add_child(fixture)
	fixture.position=game.interior.transform.affine_inverse()*item.anchor if item.inside else item.anchor
	fixture.use_working_light()
	fixture.steady=true
	var wick:=offset(item)
	fixture.candle_fixture(wick)
	fixture.lights[0].omni_range=8.
	var hook:=wick+Vector3.UP*.42
	var shoulder:Vector3
	if item.normal.y>.68:shoulder=Vector3.UP*hook.y
	elif item.normal.y<-.68:shoulder=Vector3.DOWN*.045
	else:shoulder=Vector3.UP*hook.y+item.normal*.035
	rod(fixture,Vector3.ZERO,shoulder,.017)
	rod(fixture,shoulder,hook,.014)
	if item.inside:
		for mesh:MeshInstance3D in fixture.find_children("*","MeshInstance3D",true,false):mesh.layers=2
		fixture.lights[0].light_cull_mask=2
	fixture.illumination(1.,0.)
	return fixture

func update(t:float):
	for index in mounted:
		var lamp=game.econ.gear.lamps[index]
		mounted[index].illumination(-1. if game.active and lamp.lit else 1.,t)
	if selected<0:return
	if game.page!="" or not free_to_mount():
		cancel();return
	var aimed:=aim()
	if aimed.is_empty():
		if is_instance_valid(preview):preview.hide()
		proposal.clear();return
	# The mounting arm changes direction with the surface. Reuse the preview while aiming on the same face.
	if not is_instance_valid(preview) or proposal.is_empty() or aimed.inside!=proposal.inside or offset(aimed).distance_to(offset(proposal))>.021:
		if is_instance_valid(preview):preview.queue_free()
		preview=install(aimed)
	preview.global_position=game.vessel.to_global(aimed.anchor)
	preview.show()
	proposal=aimed

func target()->int:
	if selected>=0 or not game.active or game.page!="" or game.helm or game.ashore or game.station!="" or game.passage.route!=game.passage.FREE:return -1
	var best:=REACH
	var index:=-1
	for i in mounted:
		var fixture=mounted[i]
		if not fixture.is_visible_in_tree():continue
		if bool(game.econ.gear.lamps[i].inside)!=bool(game.below):continue
		var delta:Vector3=fixture.lights[0].global_position-game.eye.global_position
		if delta.length()>=best or (-game.eye.global_basis.z).dot(delta.normalized())<.975:continue
		best=delta.length()
		index=i
	return index

func prompt()->String:
	if selected>=0:
		return "LMB hang lantern  ·  RMB cancel" if not proposal.is_empty() else "Aim at ship timber within reach  ·  RMB cancel"
	var i:=target()
	if i<0:return ""
	var lamp:Dictionary=game.econ.gear.lamps[i]
	var action:String=("L snuff" if lamp.lit else "L light") if lamp.wax>0. else ("R replace candle" if game.econ.gear.candles>0 else "Candle spent")
	return "Ship lantern · %d%% · %s · F take down"%[ceili(lamp.wax),action]

func input(e:InputEvent)->bool:
	if selected>=0:
		if e is InputEventMouseButton:
			if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:cancel()
			elif e.pressed and e.button_index==MOUSE_BUTTON_LEFT and free_to_mount() and game.page=="":
				var place:=aim()
				if not place.is_empty():
					var item:Dictionary=game.econ.gear.lamps[selected]
					item.merge(place,true);item.hull=game.econ.hull
					mounted[selected]=install(item)
					cancel();game.write_save()
			return true
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]:
			cancel()
			return e.physical_keycode==KEY_ESCAPE
		return false
	if not e is InputEventKey or not e.pressed or e.echo or e.physical_keycode not in [KEY_F,KEY_L,KEY_R]:return false
	var i:=target()
	if i<0:return false
	var item:Dictionary=game.econ.gear.lamps[i]
	match e.physical_keycode:
		KEY_F:
			if game.econ.carry_id!="" or game.angling.equipped:
				game.ui.message("Free your hands to take the lantern down.");return true
			if not game.econ.inventory_slots.accepts(game.econ,{"lantern":1}):
				game.ui.message("Inventory full. The lantern is still mounted.");return true
			item.hull=-1;item.lit=false
			mounted[i].queue_free();mounted.erase(i)
			game.ui.message("Lantern packed. Open Inventory to hang it elsewhere.")
		KEY_L:
			if item.wax>0.:item.lit=not item.lit
		KEY_R:
			if item.wax<=0. and game.econ.gear.candles>0:
				game.econ.gear.candles-=1;item.wax=100.;item.lit=false
	game.write_save()
	return true
