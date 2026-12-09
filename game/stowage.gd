extends Node
const Stores=preload("res://career/stores.gd")
const Weight = preload("res://ui/weight.gd")
# Cargo contacts run in hull coordinates. Ocean translation never teleports the bodies.
const CASK = preload("res://assets/cask.glb")
const CRATE = preload("res://assets/wooden_crate_01.glb")
const HOLD_OFFSET = Vector3(0,-60,0)
const SIGHT_RANGE = 560.0
var game
var pocket: SubViewport
var space: Node3D
var boxes := {}
var bodies := {}
var visuals := {}
var deck_width := 0.0
var length := 0.0
var draft_change:=0.
var heel_response:=1.
var mass_fraction := 0.0
var list_angle := 0.0
var trim_angle := 0.0
var last_tilt := Vector2.ZERO
var last_speed := 0.0
var legacy_mass_kg := 0.0
var previous_acceleration := Vector3.ZERO
var marked_port := -1
var held_view: Node3D
var held_key := ""
var extents := {}
var paused_space:=false
var hand_layer:=0
var hand_distance:=1.26
var poses:={}
var quiet_time:={}
# Resting friction for a loaded stack. New handling or a hard heel breaks
# the contact lock for the compartment, including everything on top.
func disturb(place:String):
	for key in bodies:
		if visuals[key].get_meta("place","")!=place:continue
		var body:RigidBody3D=bodies[key]
		if body.freeze:body.freeze=false
		body.sleeping=false
		quiet_time[key]=0.

var acceleration_field:Area3D
var wake_tilt:=Vector2.ZERO
const Supplies=preload("res://provisions.gd")

func setup(owner_game):
	game=owner_game
	pocket=SubViewport.new()
	pocket.world_3d=World3D.new()
	pocket.render_target_update_mode=SubViewport.UPDATE_DISABLED
	pocket.size=Vector2i(2,2)
	add_child(pocket)

var footprints=preload("res://hold_footprints.gd").new()
func reset_ship():
	footprints.invalidate()
	for n in visuals.values():
		if is_instance_valid(n): n.free()
	visuals.clear()
	bodies.clear()
	poses.clear()
	quiet_time.clear()
	if is_instance_valid(space): space.free()
	space=Node3D.new()
	pocket.add_child(space)
	length=game.Fleet.LENGTH[game.econ.hull]
	deck_width=game.Fleet.BEAM[game.econ.hull]
	marked_port=-1
	legacy_mass_kg=0.
	create_floors()
	acceleration_field=Area3D.new()
	acceleration_field.gravity_space_override=Area3D.SPACE_OVERRIDE_REPLACE
	var volume:=CollisionShape3D.new()
	var hull_space:=BoxShape3D.new()
	hull_space.size=Vector3(120,200,160)
	volume.shape=hull_space
	acceleration_field.add_child(volume)
	space.add_child(acceleration_field)
	wake_tilt=Vector2.ZERO
	mass_fraction=0.
	list_angle=0.
	trim_angle=0.
	last_tilt=Vector2.ZERO
	last_speed=game.speed
	previous_acceleration=Vector3.ZERO
	if is_instance_valid(held_view): held_view.free()
	held_key=""

func deck_top(z: float,x: float) -> float:
	var ship=game.vessel
	if ship.cargo_rig: return ship.cargo_rig.deck_y(z,x)
	if ship.shallop: return ship.shallop.footing(Vector2(x,z))
	return 1.075+.21*pow(maxf(-z/5.18,0.),2.6)+.145*pow(maxf(z/5.12,0.),2.5)-.023*x*x

func half_width(z: float) -> float:
	var rig=game.vessel
	var stations:Array=[]
	var widths:Array=[]
	if rig.sloop:
		stations=rig.sloop.STATION_Z
		widths=rig.sloop.HALF_BEAM
	elif rig.ketch:
		stations=rig.ketch.STATIONS
		widths=rig.ketch.WIDTHS
	elif rig.shallop:
		var u:=clampf(z/4.,-1.,1.)
		return maxf(.04,(.009+1.291*pow(1.-u*u,.98)*(1.+.035*u))*.92)
	elif rig.ocean_rig:
		var local:Vector2=rig.ocean_rig.inverse_deck(Vector2(0,z))
		return maxf(.04,rig.ocean_rig.deck_point(Vector2(rig.ocean_rig.beam(local.y),local.y),false).x-.08)
	elif rig.merchant:
		return maxf(.04,rig.merchant.beam(z)-.08)
	for i in range(1,stations.size()):
		if z<=stations[i]:
			var beam:=lerpf(widths[i-1],widths[i],clampf(inverse_lerp(stations[i-1],stations[i],z),0.,1.))
			return maxf(.04,(rig.ketch.Beam.outward(beam) if rig.ketch else beam)-.07)
	return maxf(.04,float(widths.back())-.07)

func surface_block(at: Vector3,size: Vector3,rotation:=Vector3.ZERO) -> void:
	var block:=StaticBody3D.new()
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	c.shape=shape
	block.add_child(c)
	space.add_child(block)
	block.position=at
	block.rotation=rotation

func hold_center_z() -> float:
	if game.vessel.ocean_rig: return (game.interior.first_z+game.interior.last_z)*.5
	if game.vessel.ketch: return .66
	if game.vessel.merchant: return -.70
	return 0.

func create_floors():
	var faces:=PackedVector3Array()
	var step:=length*.89/28.
	for i in 28:
		var z:=-length*.45+step*i
		var zz:=z+step
		var w:=half_width(z)
		var ww:=half_width(zz)
		for cut in 8:
			var u:=-1.+cut*.25
			var v:=u+.25
			var a:=Vector3(u*w,deck_top(z,u*w),z)
			var b:=Vector3(v*w,deck_top(z,v*w),z)
			var c:=Vector3(v*ww,deck_top(zz,v*ww),zz)
			var d:=Vector3(u*ww,deck_top(zz,u*ww),zz)
			faces.append_array(PackedVector3Array([a,c,b,a,d,c]))
		for side in [-1.,1.]:
			var mid:=(z+zz)*.5
			if absf(mid)<length*.22: # low working rail amidships
				surface_block(Vector3(side*(w+ww)*.5,deck_top(mid,side*w)+.065,mid),Vector3(.06,.13,step+.016),Vector3(0,atan2(side*(ww-w),step),0))
	var surface:=ConcavePolygonShape3D.new()
	surface.backface_collision=true
	surface.set_faces(faces)
	var deck_body:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	col.shape=surface
	deck_body.add_child(col)
	space.add_child(deck_body)
	var masts:Array=[-1.28] if game.vessel.sloop else [-1.04] if game.vessel.shallop else [-2.3,3.13] if game.vessel.ketch else [-6.,.66,7.2]
	for z0:float in masts:
		var site:=Vector2(0,z0)
		if game.vessel.ocean_rig: site=game.vessel.ocean_rig.deck_point(site,false)
		var mast:=StaticBody3D.new()
		var mast_col:=CollisionShape3D.new()
		var pole:=CylinderShape3D.new()
		pole.radius=clampf(deck_width*.046,.10,.29)
		pole.height=3.6
		mast_col.shape=pole
		mast.add_child(mast_col)
		space.add_child(mast)
		mast.position=Vector3(site.x,deck_top(site.y,site.x)+1.8,site.y)
	if game.vessel.sloop:
		for bounds:Rect2 in [game.vessel.sloop.WINDLASS]:
			var mid:=bounds.get_center()
			surface_block(Vector3(mid.x,deck_top(mid.y,mid.x)+.21,mid.y),Vector3(bounds.size.x,.42,bounds.size.y))
	if game.vessel.sloop:
		surface_block(HOLD_OFFSET+Vector3(0,.26,-2.79),Vector3(1.66,.52,.46))
	var width:float=game.interior.width
	var depth:float=game.interior.length
	var hold_center:=HOLD_OFFSET+Vector3.BACK*hold_center_z()
	surface_block(hold_center-Vector3.UP*.12,Vector3(width,.24,depth))
	if game.vessel.ketch:
		# Open at the companionway. A three-high stack cannot go through the deckhead.
		for side in [-1.,1.]:
			surface_block(HOLD_OFFSET+Vector3(side*(width*.25+.36),2.16,hold_center_z()),Vector3(width*.5-.72,.14,depth))
		surface_block(HOLD_OFFSET+Vector3(0,2.16,-2.74),Vector3(1.44,.14,3.26))
		surface_block(HOLD_OFFSET+Vector3(0,2.16,3.34),Vector3(1.44,.14,4.49))
	for side in [-1.,1.]:
		if game.vessel.ketch:
			var start_z:=hold_center_z()-depth*.5
			for j in 12:
				var a:=start_z+j*depth/12.
				var b:=a+depth/12.
				var x0:float=game.interior.working_half_width(a)
				var x1:float=game.interior.working_half_width(b)
				surface_block(HOLD_OFFSET+Vector3(side*(x0+x1)*.5,1.,(a+b)*.5),Vector3(.09,2.1,Vector2(x1-x0,b-a).length()+.015),Vector3(0,atan2(side*(x1-x0),b-a),0))
			surface_block(HOLD_OFFSET+Vector3(side*1.06,1.,3.14),Vector3(1.23,2.0,.11))
		else:
			surface_block(hold_center+Vector3(side*width*.48,1,0),Vector3(.12,2.1,depth))
		surface_block(hold_center+Vector3(0,1,side*depth*.48),Vector3(width,2.1,.12))

func size_of(box: Dictionary) -> Vector3:
	if box.kind=="Lantern":return Vector3(.18,.36,.18)
	if box.kind=="Candle":return Vector3(.05,.12,.05)
	if box.get("equipment","")=="chest":return Vector3(.82,.48,.50)
	if box.get("equipment","")=="cask":return Vector3(.57,.79,.57)
	var scale_factor:=clampf(pow(float(box.lb)/65.,.28),.75,1.24)
	return (Vector3(.55,.73,.55) if box.kind=="Barrel" else Vector3(.63,.48,.53))*scale_factor

func geometry(box: Dictionary) -> Node3D:
	if box.kind=="Chest":return make_chest()
	var root:=Node3D.new()
	if box.kind=="Candle":
		var wax:=CylinderMesh.new()
		wax.top_radius=.024;wax.bottom_radius=.025;wax.height=.12
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#dbc79a")
		var stick:=MeshInstance3D.new();stick.mesh=wax;stick.material_override=mat;root.add_child(stick)
		var wick:=StandardMaterial3D.new();wick.albedo_color=Color("#37322c")
		chest_board(root,Vector3(.004,.013,.004),Vector3.UP*.061,wick)
		return root
	if box.kind=="Lantern":
		var fixture=preload("res://weather/lanterns.gd").new()
		root.add_child(fixture)
		fixture.candle_fixture(Vector3.DOWN*.025)
		fixture.illumination(1.,0.)
		return root
	var art:Node3D=(CASK if box.kind=="Barrel" else CRATE).instantiate()
	root.add_child(art)
	if not extents.has(box.kind):
		var bounds:=AABB()
		var meshes=art.find_children("*","MeshInstance3D",true,false)
		if art is MeshInstance3D: meshes.append(art)
		for mesh:MeshInstance3D in meshes:
			var transform_in_model:=mesh.transform
			var parent:Node=mesh.get_parent()
			while parent is Node3D and parent!=root:
				transform_in_model=parent.transform*transform_in_model
				parent=parent.get_parent()
			var local:AABB=transform_in_model*mesh.get_aabb()
			bounds=local if not bounds.has_volume() else bounds.merge(local)
		extents[box.kind]=bounds
	var extent:AABB=extents[box.kind]
	var dims:=size_of(box)
	var holder:=Node3D.new()
	root.remove_child(art)
	holder.add_child(art)
	root.add_child(holder)
	holder.scale=dims/extent.size.max(Vector3.ONE*.01)
	holder.position=-extent.get_center()*holder.scale
	if box.get("equipment","")=="cask":
		var pour=preload("res://cask_pour.gd").new()
		pour.configure(game);root.add_child(pour)
	return root

func make_chest()->Node3D:
	var chest:=Node3D.new()
	var wood:=StandardMaterial3D.new()
	wood.albedo_texture=preload("res://art/merchant/merchant_structure_quartered_oak.jpg")
	wood.albedo_color=Color("#9e7956")
	var iron:=StandardMaterial3D.new()
	iron.albedo_color=Color("#39312d")
	iron.metallic=.62
	for pieces in [[Vector3(.81,.37,.49),Vector3(0,-.055,0),wood],[Vector3(.82,.10,.50),Vector3(0,.19,0),wood],[Vector3(.05,.12,.022),Vector3(0,.13,.247),iron]]:
		chest_board(chest,pieces[0],pieces[1],pieces[2])
	for x in [-.29,.29]:
		chest_board(chest,Vector3(.04,.013,.50),Vector3(x,.235,0),iron)
		for z in [-.246,.246]:chest_board(chest,Vector3(.04,.47,.011),Vector3(x,0,z),iron)
	return chest

func chest_board(host:Node3D,size:Vector3,at:Vector3,material:Material):
	var mesh:=BoxMesh.new()
	mesh.size=size
	mesh.material=material
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.position=at
	host.add_child(part)

func layer_for(node: Node,layer: int):
	if node is GeometryInstance3D: node.layers=layer
	for child in node.get_children(): layer_for(child,layer)

# Only format 0.4.22 used this spacing for old aggregate freight.
# Use it for identifying old saves, never for positioning a physical package.
func old_grid_piece(box: Dictionary, lot: Dictionary) -> bool:
	if lot.has("lb") or not box.has("at") or box.get("tipped",false): return false
	var hold:bool = box.where == "hold"
	if box.where != ("deck" if game.econ.hull == 1 else "hold"): return false
	var cols := maxi(2,floori((game.interior.width*.84 if hold else deck_width*.56)/.79))
	var rows := maxi(2,floori((game.interior.length*.85 if hold else length*.51)/.80))
	var point:Vector3 = box.at
	var col := point.x/.79+(cols-1)*.5
	var row := point.z/.79+(rows-1)*.5
	var angles:Vector3 = box.get("angles",Vector3.ZERO)
	return absf(col-roundf(col))<.075 and absf(row-roundf(row))<.075 and roundi(col)>=0 and roundi(col)<cols and roundi(row)>=0 and roundi(row)<rows and angles.length()<.13

func land_old_freight(near_origin:bool) -> int:
	var book=game.econ
	var on_pier := 0
	var at_receiving := 0
	var pier_index := 0
	for box in book.packages.values():
		if box.where=="shore" and box.port==game.last_port: pier_index += 1
	for box in book.packages.values():
		if box.has("equipment"):continue
		var lot:Dictionary=book.job(box.lot)
		var home:bool = near_origin and lot.origin == game.last_port
		if box.where in ["deck","hold"] and not box.has("at"):
			book.move_piece(box,"transit")
		elif book.check_old_layout and home and box.where in ["deck","hold"] and old_grid_piece(box,lot):
			book.move_piece(box,"transit")
		if box.where != "transit": continue
		if home:
			box.port=lot.origin
			book.move_piece(box,"staged")
			at_receiving+=1
		elif game.tied:
			box.port=game.last_port
			var spot:Vector2 = game.atlas.at(box.port,Vector2(-4.95+float(pier_index%3)*.9,-10.+float((pier_index/3)%22)*.88))
			box["at"]=Vector3(spot.x,1.44+size_of(box).y*.5+floori(pier_index/66.)*.82,spot.y)
			box["angles"]=Vector3(0, -float(game.atlas.ports[box.port].angle), 0)
			book.move_piece(box,"shore")
			pier_index+=1
			on_pier+=1
	legacy_mass_kg=0.
	for box in book.packages.values():
		if box.where=="transit": legacy_mass_kg+=float(box.lb)*.453592
	book.check_old_layout=false
	if at_receiving>0: book.cargo_notice="%d packages from the old hold are at Receiving A for hand loading." % at_receiving
	if on_pier>0: book.cargo_notice="%d legacy packages are on this pier. Carry them to Receiving A." % on_pier
	if book.transit_count()>0: book.cargo_notice="Legacy freight travels with you. Collect it on the pier at your next berth."
	return at_receiving + on_pier

func package_shape(box:Dictionary) -> Shape3D:
	var size := size_of(box)
	if box.kind=="Barrel":
		var cylinder:=CylinderShape3D.new()
		cylinder.height=size.y
		cylinder.radius=size.x*.5
		return cylinder
	var shape:=BoxShape3D.new()
	shape.size=size
	return shape

func spawn_box(box: Dictionary):
	assert(box.has("at"), "A physical package requires an actual release position.")
	var loc:String=box.where
	var art:=geometry(box)
	visuals[box.uid]=art
	if loc=="water" or loc=="shore":
		game.add_child(art)
		art.position=box.at
		art.rotation=box.get("angles",Vector3.ZERO)
		return
	var below:=loc=="hold"
	var host:Node3D=game.interior if below else game.vessel
	host.add_child(art)
	layer_for(art,2 if below else 1)
	var body:=RigidBody3D.new()
	if below:
		footprints.invalidate()
		body.set_collision_layer_value(2,true)
	body.mass=float(box.lb)*.453592
	body.continuous_cd=true
	body.linear_damp=.36
	body.angular_damp=.68
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.friction=.68
	var coll:=CollisionShape3D.new()
	coll.shape=package_shape(box)
	body.add_child(coll)
	space.add_child(body)
	disturb(loc)
	bodies[box.uid]=body
	body.position=box.at+(HOLD_OFFSET if below else Vector3.ZERO)
	body.rotation=box.get("angles",Vector3.ZERO)
	body.linear_velocity=box.get("velocity",Vector3.ZERO)
	body.angular_velocity=box.get("spin",Vector3.ZERO)
	art.position=box.at
	art.rotation=body.rotation
	poses[box.uid]=[art.transform,art.transform]

func remove_visual(uid: String):
	if bodies.has(uid):disturb(str(visuals[uid].get_meta("place","")))
	quiet_time.erase(uid)
	poses.erase(uid)
	if bodies.has(uid):
		footprints.invalidate()
		bodies[uid].free()
		bodies.erase(uid)
	if visuals.has(uid):
		if is_instance_valid(visuals[uid]): visuals[uid].free()
		visuals.erase(uid)

func sync():
	boxes=game.econ.packages
	for uid in visuals.keys():
		if not boxes.has(uid) or boxes[uid].where!=visuals[uid].get_meta("place",""): remove_visual(uid)
	for box in boxes.values():
		if box.where=="pickup" and game.ashore and box.port==game.last_port and not game.econ.packages.values().any(func(b):return b.get("shop_display",false) and b.where=="shore" and b.port==box.port):
			var merchant=game.ocean.harbors.get(box.port)
			if merchant:
				var site:Vector2=game.atlas.service_at(box.port,"shop")+Vector2(0,1.10)
				var spot:Vector2=game.atlas.at(box.port,site)
				box.where="shore"
				box.shop_display=true
				box.at=Vector3(spot.x,merchant.floor_at(site)+size_of(box).y*.5,spot.y)
				box.angles=Vector3(0,-float(game.atlas.ports[box.port].angle),0)
		if box.where=="shore" and not box.has("at"):
			box.port=game.last_port
			var q:Vector2=game.atlas.at(box.port,game.Harbor.PIER+Vector2((box.serial%4)*.55,0.))
			box["at"]=Vector3(q.x,1.72,q.y)
		if box.where in ["deck","hold","water","shore"] and not visuals.has(box.uid):
			if box.where=="shore" and (not game.tied or box.port!=game.last_port): continue
			spawn_box(box)
			visuals[box.uid].set_meta("place",box.where)
		if box.where=="shore" and visuals.has(box.uid) and (not game.tied or box.port!=game.last_port):
			remove_visual(box.uid)
	update_hand()

func update_hand():
	var book=game.econ
	if held_key!=book.carry_id or not is_instance_valid(held_view) and book.carry_id!="":
		if is_instance_valid(held_view): held_view.free()
		held_key=book.carry_id
		hand_layer=0
		if held_key!="":
			held_view=geometry(book.packages[held_key])
			game.eye.add_child(held_view)
			held_view.position=Vector3.FORWARD*hand_distance
	if held_key!="" and is_instance_valid(held_view):
		var host:Node3D=game.interior if game.below else game.vessel if not game.ashore else null
		var yaw:float=book.cargo_turn+game.eye.global_rotation.y
		var cargo:Dictionary=book.packages[held_key]
		var side:float=cargo.get("roll",PI*.5 if cargo.get("tipped",false) else 0.)
		held_view.position=Vector3.FORWARD*hand_distance
		var basis:=Basis.from_euler(Vector3(cargo.get("pitch",0.),yaw-(host.global_rotation.y if host else 0.),side))
		held_view.global_basis=host.global_basis*basis if host else basis
		if hand_layer!=(2 if game.below else 1):
			hand_layer=2 if game.below else 1
			layer_for(held_view,hand_layer)

func grab(box: Dictionary):
	var orientation:float=visuals[box.uid].global_rotation.y if visuals.has(box.uid) else game.eye.global_rotation.y
	if visuals.has(box.uid):
		box["pitch"]=visuals[box.uid].rotation.x
		box["roll"]=visuals[box.uid].rotation.z
	box.erase("shop_display")
	game.econ.move_piece(box,"hand")
	game.econ.cargo_turn=wrapf(orientation-game.eye.global_rotation.y,-PI,PI)
	sync()

func salvage_target() -> Dictionary:
	if game.ashore or game.helm or game.below: return {}
	var book=game.econ
	var candidate:Dictionary=book.packages[book.carry_id] if book.carry_id!="" else pick_target()
	if candidate.is_empty() or candidate.has("equipment") or candidate.where not in ["deck","hand"]:return {}
	return candidate if book.job(candidate.lot).get("salvage",false) else {}

func pick_target(distance:=3.0) -> Dictionary:
	var best:=distance
	var found:Dictionary={}
	var direction:Vector3=-game.eye.global_basis.z
	for uid in visuals:
		var item:Dictionary=boxes[uid]
		if (item.where=="hold")!=game.below: continue
		var node:Node3D=visuals[uid]
		var dims:=size_of(item)
		var hit=AABB(-dims*.5,dims).intersects_ray(node.to_local(game.eye.global_position),node.global_basis.inverse()*direction)
		if hit==null:continue
		var along:float=(node.to_global(hit)-game.eye.global_position).dot(direction)
		if along>=0. and along<=best:
			best=along
			found=item
	return found

func put_down(box: Dictionary) -> String:
	update_hand()
	var pos:Vector3=held_view.global_position
	var dst:="deck"
	var basis:=held_view.global_basis.orthonormalized()
	var dim:=size_of(box)

	var ship_pos:Vector3=game.vessel.to_local(pos)
	var over_deck:bool=absf(ship_pos.z)<length*.44 and absf(ship_pos.x)<half_width(ship_pos.z)
	var local:Vector2=game.atlas.local_at(game.last_port,Vector2(pos.x+game.chart_origin.x,pos.z+game.chart_origin.z))
	var harbor=game.ocean.harbors.get(game.last_port)
	if not game.below and game.tied and not over_deck and harbor and harbor.accessible(local):
		dst="shore"
		pos+=game.chart_origin
		var support:float=harbor.floor_at(local)
		var release:=Transform3D(basis,pos)*AABB(-dim*.5,dim)
		for uid in visuals:
			var other:Dictionary=boxes[uid]
			if other.where!="shore":continue
			var other_dim:=size_of(other)
			var bound: AABB=visuals[uid].transform*AABB(-other_dim*.5,other_dim)
			if absf(pos.x-bound.get_center().x)>(release.size.x+bound.size.x)*.5 or absf(pos.z-bound.get_center().z)>(release.size.z+bound.size.z)*.5:continue
			if release.position.y<bound.end.y-.025:return "Lift the package above the one on the dock."
			support=maxf(support,bound.end.y)
		pos.y=support+release.size.y*.5
		box.port=game.last_port
	elif not game.below and not over_deck and (game.ashore or absf(ship_pos.x)>half_width(ship_pos.z)+dim.length()*.45 or absf(ship_pos.z)>length*.53):
		dst="water"
		pos+=game.chart_origin
		box.port=game.last_port
	elif game.below:
		dst="hold"
		pos=game.interior.to_local(pos)
		basis=(game.interior.global_basis.inverse()*basis).orthonormalized()
		var extent:Vector3=(Transform3D(basis,Vector3.ZERO)*AABB(-dim*.5,dim)).size*.5
		var hull_limit:float=game.interior.working_half_width(pos.z) if game.vessel.ketch else game.interior.width*.48
		if absf(pos.x)+extent.x>hull_limit or absf(pos.z-hold_center_z())+extent.z>game.interior.length*.48 or pos.y+extent.y>2.05:
			return "The package needs clear space inside the hold."
		pos.y=maxf(pos.y,.025+extent.y)
	else:
		pos=game.vessel.to_local(pos)
		pos.y=maxf(pos.y,deck_top(pos.z,pos.x)+dim.y*.5+.04)
		basis=(game.vessel.global_basis.inverse()*basis).orthonormalized()
	# Refuse an obstructed release. Gravity and the colliders determine where it settles.
	if dst in ["deck","hold"]:
		var pose := Transform3D(basis,pos)
		var probe:=PhysicsShapeQueryParameters3D.new()
		probe.shape=package_shape(box)
		if dst=="hold": pose.origin+=HOLD_OFFSET
		probe.transform=pose
		probe.margin=.002
		if not space.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
			return "There is something in the way. Lift the package or move it aside."
	box["at"]=pos
	box["angles"]=basis.get_euler()
	box["velocity"]=Vector3.ZERO
	box["spin"]=Vector3.ZERO
	game.econ.move_piece(box,dst)
	sync()
	return "Released %s." % box.kind.to_lower()

func handle() -> String:
	if game.helm: return "Leave the helm to handle freight."
	var book=game.econ
	var warehouse:bool=game.ashore and game.atlas.at_receiving(game.last_port,game.foot)
	if book.carry_id!="":
		var carried:Dictionary=book.packages[book.carry_id]
		if warehouse and not carried.has("equipment"):
			var result:String=book.deliver(carried,game.last_port)
			sync()
			return result
		return put_down(carried)
	var target:=pick_target()
	if not target.is_empty():
		grab(target)
		return "%s · %s" % [Supplies.supply_name(target) if target.has("equipment") else book.freight_label(target),Weight.pounds(target.lb)]
	if game.ashore and game.foot.distance_to(game.atlas.service_at(game.last_port,"shop"))<4.:
		for item in book.packages.values():
			if item.get("shop_display",false) and item.where=="shore" and item.port==game.last_port:
				grab(item)
				return "Collected "+Supplies.supply_name(item)+"."
	if warehouse:
		var harbor=game.ocean.harbors.get(game.last_port)
		var obj=harbor.look_at_package(game.eye.global_position,-game.eye.global_basis.z) if harbor else null
		if obj and book.packages.has(obj.get_meta("package","")):
			var specific:Dictionary=book.packages[obj.get_meta("package")]
			if specific.where=="staged":
				grab(specific)
				return "%s · %s" % [book.freight_label(specific),Weight.pounds(specific.lb)]
		return "Aim at a marked crate or barrel in the receiving bay."
	return "Look at a package within reach."

func snapshot():
	for uid in bodies:
		var b:RigidBody3D=bodies[uid]
		var box:Dictionary=boxes[uid]
		box.at=b.position-(HOLD_OFFSET if box.where=="hold" else Vector3.ZERO)
		box["angles"]=b.rotation
		box["velocity"]=b.linear_velocity
		box["spin"]=b.angular_velocity

func spill_tick(view:Node3D,box:Dictionary,up_dot:float,dt:float):
	if box.get("equipment","")!="cask":return
	var rate:=Supplies.spill(box,up_dot,dt)
	var jet=view.get_node_or_null("WaterPour")
	if jet:jet.flow(rate,box.where)

func step(dt: float):
	var e=game.econ
	var kg:=legacy_mass_kg
	var lateral:=0.
	var longitudinal:=0.
	var vertical:=0.
	if is_instance_valid(game.frost):
		kg+=game.frost.mass_kg;lateral+=game.frost.moment.x;longitudinal+=game.frost.moment.z;vertical+=game.frost.moment.y
	if not game.ashore:
		var bag_kg:=Stores.carried(e)*.001
		kg+=bag_kg;vertical+=bag_kg*(game.vessel.deck_height()+.8)
		lateral+=bag_kg*game.deck.x;longitudinal+=bag_kg*game.deck.y
	for lamp in e.gear.lamps:
		if lamp.hull==e.hull:
			var mass:=Stores.grams("lantern")*.001
			kg+=mass
			var socket:Vector3=lamp.get("anchor",Vector3.ZERO)
			lateral+=socket.x*mass;longitudinal+=socket.z*mass;vertical+=socket.y*mass
	for grate in e.pantry.grates:
		for group in [grate.input,grate.output]:
			for meal in group:kg+=Stores.meal(meal)*.001
	var tilted:Vector3=game.vessel.global_basis.inverse()*Vector3.DOWN
	var acceleration:Vector3=Vector3(-game.speed*game.turn,0.,clampf((game.speed-last_speed)/maxf(dt,.001),-2.,2.))
	last_speed=game.speed
	var gravity:Vector3=tilted*9.8+acceleration
	acceleration_field.gravity_direction=gravity.normalized()
	acceleration_field.gravity=gravity.length()
	var lean:=Vector2(tilted.x,tilted.z)
	var wake:=lean.distance_to(wake_tilt)>.075 or acceleration.distance_to(previous_acceleration)>.32
	if wake:wake_tilt=lean
	for uid in bodies.keys():
		var body:RigidBody3D=bodies[uid]
		var box:Dictionary=boxes[uid]
		var hold:bool=box.where=="hold"
		var local:=body.position-(HOLD_OFFSET if hold else Vector3.ZERO)
		if not hold and (local.y<deck_top(local.z,local.x)-.9 or absf(local.z)>length*.62):
			var world:Vector3=game.vessel.to_global(local)+game.chart_origin
			box.at=world
			box["angles"]=body.rotation
			box["port"]=game.last_port if game.tied else -1
			e.move_piece(box,"water")
			game.ui.message("%s overboard!"%(Supplies.supply_name(box) if box.has("equipment") else e.job(box.lot).good.capitalize()))
			remove_visual(uid)
			spawn_box(box)
			visuals[uid].set_meta("place","water")
			continue
		# Ignore sub-millimetre solver corrections after a package settles.
		# Free fall cannot satisfy this dwell test under gravity.
		var hard:=Vector2(gravity.x,gravity.z).length()>absf(gravity.y)*.31
		if hard and body.freeze:body.freeze=false
		if not body.freeze:
			if wake and body.sleeping:body.sleeping=false
			var resting:=not hard and body.linear_velocity.length_squared()<.0025 and body.angular_velocity.length_squared()<.0144
			quiet_time[uid]=float(quiet_time.get(uid,0.))+dt if resting else 0.
			if quiet_time[uid]>.55:
				body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
				body.freeze=true
		var pair:Array=poses[uid]
		pair[0]=pair[1]
		pair[1]=Transform3D(body.basis,local)
		if box.get("equipment","")=="cask":
			spill_tick(visuals[uid],box,(game.vessel.global_basis*body.basis.y).y,dt)
			if absf(body.mass-box.lb*.453592)>.05:body.mass=box.lb*.453592
		if box.get("equipment","")=="chest":
			body.mass=box.lb*.453592+Stores.chest(e,box)*.001
		vertical+=body.mass*(local.y+(0. if not hold else game.interior.position.y))
		kg+=body.mass
		lateral+=body.mass*local.x
		longitudinal+=body.mass*local.z
	last_tilt=Vector2(tilted.x,tilted.z)
	previous_acceleration=acceleration
	if e.carry_id!="" and is_instance_valid(held_view):
		spill_tick(held_view,e.packages[e.carry_id],held_view.global_basis.y.y,dt)
	if e.carry_id!="" and not game.ashore:
		var hand_mass:float=e.packages[e.carry_id].lb*.453592
		if e.packages[e.carry_id].get("equipment","")=="chest":hand_mass+=Stores.chest(e,e.packages[e.carry_id])*.001
		kg+=hand_mass
		lateral+=hand_mass*game.deck.x
		longitudinal+=hand_mass*game.deck.y
	var rated:float=game.Fleet.SLOTS[e.hull]*30.
	mass_fraction=kg/rated
	# Archimedes' displacement with a hull-shaped waterplane; high loads reduce the righting lever.
	draft_change=kg/(1025.*length*deck_width*.66)
	var lightship_kg:float=1025.*length*deck_width*.56*maxf(.60,deck_width*.29)
	var raised_cg:=vertical/maxf(1.,lightship_kg+kg)
	heel_response=clampf(1./maxf(.42,1.-raised_cg/(deck_width*.27)),.7,2.35)
	list_angle=lerpf(list_angle,clampf(-lateral*heel_response/(rated*deck_width*.48)*.48,-.42,.42),1.-exp(-dt*1.5))
	trim_angle=lerpf(trim_angle,clampf(longitudinal/(rated*length*.38)*.22,-.17,.17),1.-exp(-dt*1.5))
	for uid in visuals.keys():
		var box:Dictionary=boxes[uid]
		if box.where=="shore" and box.get("equipment","")=="cask":spill_tick(visuals[uid],box,visuals[uid].basis.y.y,dt)
		if box.where!="water": continue
		if box.get("equipment","")=="cask":spill_tick(visuals[uid],box,0.,dt)
		var world:Vector3=box.at
		var at:=Vector2(world.x,world.z)
		if at.distance_to(game.p)>SIGHT_RANGE or (game.tied and box.get("port",-1)!=game.last_port):
			remove_visual(uid)
			e.lose_piece(box)
			continue
		var flow:=Vector2(-sin(game.from),cos(game.from))*.065
		at+=flow*dt
		world=Vector3(at.x,game.ocean.wave(at,game.clock,game.storm)+.07,at.y)
		box.at=world
		visuals[uid].position=world
		visuals[uid].rotation.z=.12*sin(game.clock+box.serial)

func set_paused(value: bool):
	if is_instance_valid(pocket) and paused_space!=value:
		paused_space=value
		PhysicsServer3D.space_set_active(pocket.world_3d.space,not value)

# Query the actual rigid-body shapes, including rotated stacks and tipped barrels.
# Bit 2 is additional query visibility only. Existing freight contacts stay on bit 1.
var walker:PhysicsShapeQueryParameters3D
func occupied_floor(at:Vector2)->bool:
	if bodies.is_empty():return false
	if footprints.frame==Engine.get_physics_frames():return footprints.blocked(self,at)
	if not footprints.bins.is_empty():footprints.bins.clear()
	if walker==null:
		walker=PhysicsShapeQueryParameters3D.new()
		var cylinder:=CylinderShape3D.new()
		cylinder.radius=preload("res://hold_floor.gd").RADIUS
		cylinder.height=1.49
		walker.shape=cylinder
		walker.collision_mask=2
	walker.transform=Transform3D(Basis.IDENTITY,HOLD_OFFSET+Vector3(at.x,.795,at.y))
	return not space.get_world_3d().direct_space_state.intersect_shape(walker,1).is_empty()

func blocks_walk(here: Vector2, next: Vector2, below: bool) -> bool:
	if below:return occupied_floor(next)
	var where:="deck"
	for uid in bodies:
		if boxes[uid].where!=where: continue
		var p:Vector3=visuals[uid].position
		var size:=size_of(boxes[uid])
		var local:=Transform3D(bodies[uid].basis,p)
		var bounds:AABB=local*AABB(-size*.5,size)
		var floor_y:=0. if below else deck_top(next.y,next.x)
		if bounds.position.y>floor_y+1.68 or bounds.end.y<floor_y+.05:continue
		var hull:=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(.14)
		if hull.has_point(next) and (not hull.has_point(here) or next.distance_squared_to(hull.get_center())<here.distance_squared_to(hull.get_center())):return true
	return false


func draw_cargo():
	var fraction:=Engine.get_physics_interpolation_fraction()
	for uid in poses:
		var pair:Array=poses[uid]
		visuals[uid].transform=pair[0].interpolate_with(pair[1],fraction)
	if held_key!="":update_hand()

func turn_held(dt:float,direction:float,pitch_axis:bool,roll_axis:bool):
	var box:Dictionary=game.econ.packages[game.econ.carry_id]
	if pitch_axis:box["pitch"]=wrapf(float(box.get("pitch",0.))+direction*dt*2.3,-PI,PI)
	elif roll_axis:box["roll"]=wrapf(float(box.get("roll",0.))+direction*dt*2.3,-PI,PI)
	else:game.econ.cargo_turn=wrapf(game.econ.cargo_turn+direction*dt*2.3,-PI,PI)


func unpack_supply(id:String)->bool:
	var e=game.econ
	if e.carry_id!="" or game.helm or game.station!="" or game.passage.route!=game.passage.FREE or game.angling.equipped:return false
	var kit:={"equipment":"","lot":-1,"where":"inventory","port":game.last_port}
	if id=="candle" and e.gear.candles>0:
		e.gear.candles-=1
		kit.merge({"kind":"Candle","lb":Stores.loose_pounds("candle")})
		kit.equipment="candle"
	elif id.begins_with("lantern/"):
		var index:=int(id.get_slice("/",1))
		if index<0 or index>=e.gear.lamps.size() or e.gear.lamps[index].hull!=-1:return false
		e.gear.lamps[index].hull=-3
		kit.merge({"kind":"Lantern","lb":Stores.loose_pounds("lantern"),"lamp":index})
		kit.equipment="lantern"
	else:return false
	e.serial+=1
	kit.uid="supply-"+str(e.serial)
	kit.serial=e.serial
	e.packages[kit.uid]=kit
	grab(kit)
	return true

func pack_supply(kit:Dictionary):
	if kit.equipment=="candle":game.econ.gear.candles+=1
	elif kit.equipment=="lantern":game.econ.gear.lamps[kit.lamp].hull=-1
	else:return
	game.econ.packages.erase(kit.uid)
	remove_visual(kit.uid)
	sync()
