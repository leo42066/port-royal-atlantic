extends Node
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

func setup(owner_game):
	game=owner_game
	pocket=SubViewport.new()
	pocket.world_3d=World3D.new()
	pocket.render_target_update_mode=SubViewport.UPDATE_DISABLED
	pocket.size=Vector2i(2,2)
	add_child(pocket)

func reset_ship():
	for n in visuals.values():
		if is_instance_valid(n): n.free()
	visuals.clear()
	bodies.clear()
	if is_instance_valid(space): space.free()
	space=Node3D.new()
	pocket.add_child(space)
	length=game.Fleet.LENGTH[game.econ.hull]
	deck_width=game.Fleet.BEAM[game.econ.hull]
	marked_port=-1
	legacy_mass_kg=0.
	create_floors()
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
			return maxf(.04,lerpf(widths[i-1],widths[i],clampf(inverse_lerp(stations[i-1],stations[i],z),0.,1.))-.07)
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
		for bounds:Rect2 in [game.vessel.sloop.WINDLASS,game.vessel.sloop.BINNACLE]:
			var mid:=bounds.get_center()
			surface_block(Vector3(mid.x,deck_top(mid.y,mid.x)+.21,mid.y),Vector3(bounds.size.x,.42,bounds.size.y))
	if game.vessel.sloop:
		surface_block(HOLD_OFFSET+Vector3(0,.26,-2.79),Vector3(1.66,.52,.46))
	var width:float=game.interior.width
	var depth:float=game.interior.length
	var hold_center:=HOLD_OFFSET+Vector3.BACK*hold_center_z()
	surface_block(hold_center-Vector3.UP*.12,Vector3(width,.24,depth))
	for side in [-1.,1.]:
		surface_block(hold_center+Vector3(side*width*.48,1,0),Vector3(.12,2.1,depth))
		surface_block(hold_center+Vector3(0,1,side*depth*.48),Vector3(width,2.1,.12))

func size_of(box: Dictionary) -> Vector3:
	var scale_factor:=clampf(pow(float(box.lb)/65.,.28),.75,1.24)
	return (Vector3(.55,.73,.55) if box.kind=="Barrel" else Vector3(.63,.48,.53))*scale_factor

func geometry(box: Dictionary) -> Node3D:
	var root:=Node3D.new()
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
	return root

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
	body.mass=float(box.lb)*.453592
	body.continuous_cd=true
	body.linear_damp=.18
	body.angular_damp=.26
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.friction=.68
	var coll:=CollisionShape3D.new()
	coll.shape=package_shape(box)
	body.add_child(coll)
	space.add_child(body)
	bodies[box.uid]=body
	body.position=box.at+(HOLD_OFFSET if below else Vector3.ZERO)
	body.rotation=box.get("angles",Vector3.ZERO)
	body.linear_velocity=box.get("velocity",Vector3.ZERO)
	body.angular_velocity=box.get("spin",Vector3.ZERO)
	art.position=box.at
	art.rotation=body.rotation

func remove_visual(uid: String):
	if bodies.has(uid):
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
			held_view.position=Vector3(.26,-.28,-1.16)
	if held_key!="" and is_instance_valid(held_view):
		var host:Node3D=game.interior if game.below else game.vessel if not game.ashore else null
		var yaw:float=book.cargo_turn+game.eye.global_rotation.y
		var side:float=PI*.5 if book.packages[held_key].get("tipped",false) else 0.
		var basis:=Basis.from_euler(Vector3(0,yaw-(host.global_rotation.y if host else 0.),side))
		held_view.global_basis=host.global_basis*basis if host else basis
		if hand_layer!=(2 if game.below else 1):
			hand_layer=2 if game.below else 1
			layer_for(held_view,hand_layer)

func grab(box: Dictionary):
	var orientation:float=visuals[box.uid].global_rotation.y if visuals.has(box.uid) else game.eye.global_rotation.y
	game.econ.move_piece(box,"hand")
	game.econ.cargo_turn=wrapf(orientation-game.eye.global_rotation.y,-PI,PI)
	sync()

func salvage_target() -> Dictionary:
	if game.ashore or game.helm or game.below: return {}
	var book=game.econ
	var candidate:Dictionary=book.packages[book.carry_id] if book.carry_id!="" else pick_target()
	if candidate.is_empty() or candidate.where not in ["deck","hand"]:return {}
	return candidate if book.job(candidate.lot).get("salvage",false) else {}

func pick_target(distance:=3.0) -> Dictionary:
	var best:=distance
	var found:Dictionary={}
	var direction:Vector3=-game.eye.global_basis.z
	for uid in visuals:
		var item:Dictionary=boxes[uid]
		if (item.where=="hold")!=game.below: continue
		var offset:Vector3=visuals[uid].global_position-game.eye.global_position
		var along:=offset.dot(direction)
		if along<0. or along>best: continue
		if (offset-direction*along).length() <= size_of(item).length()*.46:
			best=along
			found=item
	return found

func put_down(box: Dictionary) -> String:
	var pos:Vector3=game.eye.to_global(Vector3(.26,-.28,-1.16))
	var dst:="deck"
	var angle:float=game.econ.cargo_turn+game.eye.global_rotation.y
	var dim:=size_of(box)
	if box.get("tipped",false): dim=Vector3(dim.y,dim.x,dim.z)
	var ship_pos:Vector3=game.vessel.to_local(pos)
	var over_deck:bool=absf(ship_pos.z)<length*.44 and absf(ship_pos.x)<half_width(ship_pos.z)
	var local:Vector2=game.atlas.local_at(game.last_port,Vector2(pos.x,pos.z))
	var harbor=game.ocean.harbors.get(game.last_port)
	if not game.below and game.tied and not over_deck and harbor and harbor.accessible(local):
		dst="shore"
		pos.y=harbor.floor_at(local)+dim.y*.5
		box.port=game.last_port
	elif game.ashore and not over_deck:
		dst="water"
		box.port=game.last_port
	elif game.below:
		dst="hold"
		pos=game.interior.to_local(pos)
		if absf(pos.x)>game.interior.width*.48 or absf(pos.z-hold_center_z())>game.interior.length*.48 or pos.y+dim.y*.5>2.05:
			return "The package needs clear space inside the hold."
		pos.y=maxf(pos.y,.025+dim.y*.5)
		angle-=game.interior.global_rotation.y
	else:
		pos=game.vessel.to_local(pos)
		pos.y=maxf(pos.y,deck_top(pos.z,pos.x)+dim.y*.5+.04)
		angle-=game.vessel.global_rotation.y
	# Refuse an obstructed release. Gravity and the colliders determine where it settles.
	if dst in ["deck","hold"]:
		var pose := Transform3D(Basis.from_euler(Vector3(0,angle,PI*.5 if box.get("tipped",false) else 0.)),pos)
		var probe:=PhysicsShapeQueryParameters3D.new()
		probe.shape=package_shape(box)
		if dst=="hold": pose.origin+=HOLD_OFFSET
		probe.transform=pose
		probe.margin=.002
		if not space.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
			return "There is something in the way. Lift the package or move it aside."
	box["at"]=pos
	box["angles"]=Vector3(0,angle,PI*.5 if box.get("tipped",false) else 0.)
	box["velocity"]=Vector3.ZERO
	box["spin"]=Vector3.ZERO
	game.econ.move_piece(box,dst)
	sync()
	return "Released %s." % box.kind.to_lower()

func handle() -> String:
	if game.helm: return "Leave the helm to handle freight."
	var book=game.econ
	var warehouse:bool=game.ashore and game.foot.distance_to(game.atlas.service_at(game.last_port,"receiving"))<5.
	if book.carry_id!="":
		var carried:Dictionary=book.packages[book.carry_id]
		if warehouse:
			var result:String=book.deliver(carried,game.last_port)
			sync()
			return result
		return put_down(carried)
	var target:=pick_target()
	if not target.is_empty():
		grab(target)
		return "%s · %d lb" % [book.job(target.lot).good.capitalize(),target.lb]
	if warehouse:
		var harbor=game.ocean.harbors.get(game.last_port)
		var obj=harbor.look_at_package(game.eye.global_position,-game.eye.global_basis.z) if harbor else null
		if obj and book.packages.has(obj.get_meta("package","")):
			var specific:Dictionary=book.packages[obj.get_meta("package")]
			if specific.where=="staged":
				grab(specific)
				return "%s · %d lb" % [specific.kind,specific.lb]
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

func step(dt: float):
	var e=game.econ
	var kg:=legacy_mass_kg
	var lateral:=0.
	var longitudinal:=0.
	var tilted:Vector3=game.vessel.global_basis.inverse()*Vector3.DOWN
	var acceleration:Vector3=Vector3(-game.speed*game.turn,0.,clampf((game.speed-last_speed)/maxf(dt,.001),-2.,2.))
	last_speed=game.speed
	var gravity:Vector3=(tilted-Vector3.DOWN)*9.8+acceleration
	for uid in bodies.keys():
		var body:RigidBody3D=bodies[uid]
		var box:Dictionary=boxes[uid]
		var hold:bool=box.where=="hold"
		var local:=body.position-(HOLD_OFFSET if hold else Vector3.ZERO)
		if not hold and (local.y<deck_top(local.z,local.x)-.9 or absf(local.z)>length*.62):
			var world:Vector3=game.vessel.to_global(local)
			box.at=world
			box["angles"]=body.rotation
			box["port"]=game.last_port if game.tied else -1
			e.move_piece(box,"water")
			game.ui.message("%s overboard!"%e.job(box.lot).good.capitalize())
			remove_visual(uid)
			spawn_box(box)
			visuals[uid].set_meta("place","water")
			continue
		# Sleeping bodies need waking only when the deck inclination changes appreciably.
		if not body.sleeping or Vector2(tilted.x,tilted.z).distance_to(last_tilt)>.025 or acceleration.distance_to(previous_acceleration)>.18:
			body.apply_central_force(gravity*body.mass)
		var art:Node3D=visuals[uid]
		art.transform=Transform3D(body.basis,local)
		kg+=body.mass
		lateral+=body.mass*local.x
		longitudinal+=body.mass*local.z
	last_tilt=Vector2(tilted.x,tilted.z)
	previous_acceleration=acceleration
	if e.carry_id!="" and not game.ashore:
		var hand_mass:float=e.packages[e.carry_id].lb*.453592
		kg+=hand_mass
		lateral+=hand_mass*game.deck.x
		longitudinal+=hand_mass*game.deck.y
	var rated:float=game.Fleet.SLOTS[e.hull]*30.
	mass_fraction=kg/rated
	list_angle=lerpf(list_angle,clampf(-lateral/(rated*deck_width*.48)*.48,-.42,.42),1.-exp(-dt*1.5))
	trim_angle=lerpf(trim_angle,clampf(longitudinal/(rated*length*.38)*.22,-.17,.17),1.-exp(-dt*1.5))
	for uid in visuals.keys():
		var box:Dictionary=boxes[uid]
		if box.where!="water": continue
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

func blocks_walk(here: Vector2, next: Vector2, below: bool) -> bool:
	var where:="hold" if below else "deck"
	for uid in bodies:
		if boxes[uid].where!=where: continue
		var p:Vector3=visuals[uid].position
		var center:=Vector2(p.x,p.z)
		var limit:=size_of(boxes[uid]).x*.45+.14
		if next.distance_to(center)<limit and next.distance_squared_to(center)<here.distance_squared_to(center): return true
	return false
