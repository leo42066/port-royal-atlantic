extends Node3D
## Paths use vessel coordinates. The pier endpoint stays on the fixed wharf.
enum { FREE, GANGWAY, STAIRS }
const HALF_WALK := 0.51 # Matches the 1.02 m wide boards.
var game
var route := FREE
var progress := 0.0
var lane := 0.0
var hatch_open := false
var upper := Vector2.ZERO
var lower := Vector2.ZERO
var hatch_center := Vector2.ZERO
var opening_half := Vector2.ZERO
var door_rig
var leaves: Array[MeshInstance3D] = []
var ramp_z := 0.0
var deck_end := Vector2.ZERO
var pier_end := Vector2.ZERO
var rail_end := Vector2.ZERO
var timber := StandardMaterial3D.new()
var gangway := Node3D.new()
var stairs := Node3D.new()
var boards: Array[MeshInstance3D] = []

func setup(owner_game):
	game = owner_game
	timber.albedo_texture = preload("res://assets/deck.jpg")
	timber.albedo_color = Color("#b2a086")
	timber.roughness = .87
	add_child(gangway)
	add_child(stairs)
	for i in 2:
		boards.append(plank(gangway))

func plank(parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	node.material_override = timber
	node.layers = 3
	parent.add_child(node)
	return node

func fit():
	route = FREE
	hatch_open = false
	leaves.clear()
	for old in stairs.get_children():
		old.free()
	# The starter rigs have very little room between the mast and the windlass.
	# Put both ends of the walking lane over a clear patch of deck.
	ramp_z = -1.66 if game.vessel.sloop else -2.24 if game.vessel.shallop else -game.stow.length*.24
	door_rig = game.vessel.cargo_rig if game.vessel.cargo_rig else game.vessel.sloop
	if not door_rig:
		stairs.hide()
		return
	var hinges: Array = door_rig.hatch_hinges if game.vessel.sloop else door_rig.covers
	for hinge in hinges:
		for child in hinge.get_children():
			if child is MeshInstance3D:
				leaves.append(child)
				var timber:=StandardMaterial3D.new()
				timber.albedo_texture=preload("res://art/surfaces/brown_planks_03_diff_1k.jpg")
				timber.uv1_triplanar=true;timber.uv1_scale=Vector3(.64,.64,.64)
				timber.roughness=.82;timber.cull_mode=BaseMaterial3D.CULL_DISABLED
				for j in child.mesh.get_surface_count():
					var mat:Material=child.get_active_material(j)
					if not mat or not "iron" in str(mat.resource_name).to_lower():child.set_surface_override_material(j,timber)
	if game.vessel.ketch:
		for hinge in hinges:
			var lip:=MeshInstance3D.new()
			var board:=BoxMesh.new()
			board.size=Vector3(.702,.202,.065)
			var wood:=StandardMaterial3D.new()
			wood.albedo_texture=preload("res://art/surfaces/brown_planks_03_diff_1k.jpg")
			wood.albedo_color=Color("#ab8460");wood.roughness=.86
			board.material=wood;lip.mesh=board;lip.name="GrateEndRail"
			hinge.add_child(lip)
			var x:float=signf(game.vessel.to_local(hinge.global_position).x)*.358
			lip.global_transform=game.vessel.global_transform*Transform3D(Basis.IDENTITY,Vector3(x,1.59,.988))
	var mid: Vector3 = game.vessel.to_local((hinges[0].global_position + hinges[1].global_position) * .5)
	hatch_center = Vector2(mid.x,mid.z)
	var aft_lip := 1.05 if game.vessel.sloop else 1.29 if game.vessel.ketch else 1.83
	if game.vessel.ocean_rig:
		aft_lip *= float(door_rig.scale.z)
	var half_span:float = absf(hinges[0].position.x)
	if game.vessel.ocean_rig:
		half_span *= float(door_rig.scale.x)
	opening_half = Vector2(half_span,aft_lip-.12)
	if game.vessel.sloop or game.vessel.ketch:
		preload("res://open_companionway.gd").fit(game.vessel)
	upper = hatch_center + Vector2(0.,aft_lip)
	lower = hatch_center + Vector2(0.,-aft_lip * .60)
	var top: Vector3 = upper_floor()
	var bottom: Vector3 = lower_floor()
	var count := maxi(5,ceili((top.y-bottom.y)/.24))
	var width := 2.*minf(opening_half.x-.07,.79)
	var tread_depth := absf(top.z-bottom.z)/count
	for i in count:
		var step := plank(stairs)
		step.scale = Vector3(width,.065,tread_depth+.025)
		step.position = bottom.lerp(top,(float(i)+.5)/count)-Vector3.UP*.0325
		if game.vessel.ketch:
			game.stow.surface_block(game.stow.HOLD_OFFSET+step.position-game.interior.position,step.scale)
	for side in [-1.,1.]:
		var stringer := plank(stairs)
		var offset := Vector3(side*(width*.5-.04),-.10,0)
		span(stringer,bottom+offset,top+offset,.055,.13)
	stairs.hide()

func upper_floor() -> Vector3:
	return Vector3(upper.x,game.stow.deck_top(upper.y,upper.x),upper.y)

func lower_floor() -> Vector3:
	return game.interior.position + Vector3(lower.x,.02,lower.y)

func span(node: MeshInstance3D,a: Vector3,b: Vector3,width: float,thickness: float):
	var long := (b-a).normalized()
	var across := Vector3.UP.cross(long).normalized()
	var up := long.cross(across).normalized()
	node.transform = Transform3D(Basis(across*width,up*thickness,long*a.distance_to(b)),(a+b)*.5-up*thickness*.5)

func bearing() -> float:
	return float(game.atlas.ports[game.last_port].angle)

func draw():
	gangway.visible = game.active and game.tied
	stairs.visible = game.active and hatch_open
	if stairs.visible:
		stairs.global_transform = game.vessel.global_transform
	if not gangway.visible:
		return
	var reverse := cos(game.heading-bearing()) < 0.
	var side := 1. if reverse else -1.
	var beam: float = game.stow.half_width(ramp_z)
	deck_end = Vector2(side*maxf(.06,beam-.92),ramp_z)
	rail_end = Vector2(side*(beam+.04),ramp_z)
	pier_end = Vector2(-3.65,-ramp_z if reverse else ramp_z)
	var points := gangway_points()
	span(boards[0],points[0],points[1],1.02,.075)
	span(boards[1],points[1],points[2],1.02,.075)

func gangway_points() -> PackedVector3Array:
	var deck_y: float = game.stow.deck_top(deck_end.y,deck_end.x)
	var inner: Vector3 = game.vessel.to_global(Vector3(deck_end.x,deck_y+.015,deck_end.y))
	var rail_y:float=.95+.12*pow(ramp_z/4.,2.) if game.vessel.shallop else game.stow.deck_top(rail_end.y,rail_end.x)+.72
	var rail: Vector3 = game.vessel.to_global(Vector3(rail_end.x,rail_y,rail_end.y))
	var dock: Vector2 = game.atlas.at(game.last_port,pier_end)
	return PackedVector3Array([inner,rail,Vector3(dock.x,1.46,dock.y)-game.chart_origin])

func under_steps(p:Vector2,opening:=false)->bool:
	if not door_rig or (not opening and not hatch_open):return false
	if absf(p.x-lower.x)>minf(opening_half.x-.07,.79)+.15:return false
	var along:=p.y-lower.y
	if along<=.025 or p.y>upper.y+.15:return false
	# Only the section with insufficient standing room obstructs the sole.
	var rise:=upper_floor().y-lower_floor().y
	return (along-.15)*rise/(upper.y-lower.y)<1.72

func near_hatch() -> bool:
	return door_rig != null and not game.ashore and not game.helm and not game.in_aft_cabin() and game.station=="" and (game.below_at if game.below else game.deck).distance_to(hatch_center)<maxf(2.6,upper.y-hatch_center.y+.65)

func aiming_at_door() -> bool:
	if not near_hatch():
		return false
	var start: Vector3 = game.eye.global_position
	var end: Vector3 = start - game.eye.global_basis.z * 3.4
	for leaf in leaves:
		if leaf.get_aabb().grow(.07).intersects_segment(leaf.to_local(start),leaf.to_local(end)) != null:
			return true
	return false

func on_opening(point: Vector2) -> bool:
	var d := (point-hatch_center).abs()
	return d.x<opening_half.x and d.y<opening_half.y

func overlaps_lids(point: Vector2, radius: float) -> bool:
	var d := (point-hatch_center).abs()
	return d.x<opening_half.x+radius and d.y<opening_half.y+radius

func toggle_hatch():
	if route != FREE or game.ashore or game.helm:
		return
	if not door_rig:
		game.ui.message("This open shallop carries freight on deck.")
		return
	if not near_hatch():
		game.ui.message("Walk to the cargo hatch amidships.")
		return
	if not game.below and on_opening(game.deck):
		game.ui.message("Step clear of the hatch doors.")
		return
	if not hatch_open:
		if game.below and under_steps(game.below_at,true):
			game.ui.message("Step clear of the stairs before opening the hatch.")
			return
		for uid in game.stow.bodies:
			if game.stow.boxes[uid].where!="deck":
				continue
			var pos:Vector3=game.stow.bodies[uid].position
			var size:Vector3=game.stow.size_of(game.stow.boxes[uid])
			if overlaps_lids(Vector2(pos.x,pos.z),maxf(size.x,size.z)*.5):
				game.ui.message("Move the freight off the hatch doors first.")
				return
	hatch_open = not hatch_open
	game.ui.message("Cargo hatch open. Walk down the steps from the aft end." if hatch_open else "Cargo hatch closed.")

func start(kind: int,t: float,offset: float):
	route = kind
	progress = t
	var width := stair_lane() if kind==STAIRS else HALF_WALK
	lane = clampf(offset,-width,width)
	if game.angling.equipped:
		game.angling.put_away(false)

# Enter from the approach side only. Walking across an endpoint or stepping
# away from it doesn't put someone onto the plank.
func stair_lane() -> float:
	return minf(opening_half.x-.16,.68)

func crosses(old: Vector2,delta: Vector2,mouth: Vector2,along: Vector2,reach: float) -> bool:
	var distance := (old-mouth).dot(along)
	return delta.dot(along)>.00001 and distance >= -reach and distance <= .23 and distance+delta.dot(along)>=-.025 and absf((old+delta-mouth).dot(along.orthogonal())) <= stair_lane()+.035

func try_enter(delta: Vector2) -> bool:
	if route!=FREE or game.in_aft_cabin():
		return false
	if game.tied and not game.below:
		var shore:bool=game.ashore
		var mouth:=pier_end if shore else deck_end
		var old:Vector2=game.foot if shore else game.deck
		var along:=Vector2.RIGHT if shore else Vector2(signf(rail_end.x-deck_end.x),0)
		var after:=old+delta-mouth
		var before:=old-mouth
		var depth:=after.dot(along)
		var width:=HALF_WALK+.10
		var from_end:=delta.dot(along)>.00001 and before.dot(along)<=.16 and depth>=-.025
		var from_side:=absf(before.y)>HALF_WALK and absf(after.y)<absf(before.y) and depth>.075
		if depth<=.75 and absf(after.y)<=width and (from_end or (absf(after.y)<=HALF_WALK and from_side)):
			var pts:=gangway_points()
			var total:=pts[0].distance_to(pts[1])+pts[1].distance_to(pts[2])
			var reach:=pts[2]-pts[1] if shore else pts[1]-pts[0]
			var fraction:=maxf(0.,depth)*reach.length()/maxf(.01,Vector2(reach.x,reach.z).length())/total
			start(GANGWAY,clampf(1.-fraction if shore else fraction,0.,1.),after.y*(cos(game.heading-bearing()) if shore else 1.))
			return true
	if hatch_open and not game.ashore and door_rig.hatch_angle > 1.15:
		var point: Vector2 = game.below_at if game.below else game.deck
		var mouth := lower if game.below else upper
		var direction := Vector2.DOWN if game.below else Vector2.UP
		if crosses(point,delta,mouth,direction,.30):
			start(STAIRS,1. if game.below else 0.,point.x-mouth.x)
			return true
	return false

func leave_gangway(shore:bool,at:Vector2):
	var old_frame:=bearing() if game.ashore else float(game.heading)
	game.ashore=shore
	game.yaw=wrapf(game.yaw+old_frame-(bearing() if shore else game.heading),-PI,PI)
	if shore:game.foot=at
	else:game.deck=at
	route=FREE

func step_off_side(offset:float)->bool:
	var pts:=gangway_points()
	var first:=pts[0].distance_to(pts[1])
	var second:=pts[1].distance_to(pts[2])
	var distance:float=progress*(first+second)
	var floor_pos:=pts[0].lerp(pts[1],distance/first) if distance<=first else pts[1].lerp(pts[2],(distance-first)/second)
	floor_pos+=game.vessel.global_basis.z*offset
	var harbor=game.ocean.harbors.get(game.last_port)
	var pier:Vector2=game.atlas.local_at(game.last_port,Vector2(floor_pos.x+game.chart_origin.x,floor_pos.z+game.chart_origin.z))
	if harbor and harbor.on_pier(pier) and absf(floor_pos.y-1.44)<.49:
		leave_gangway(true,pier)
		return true
	var local:Vector3=game.vessel.to_local(floor_pos)
	var dest:=Vector2(local.x,local.z)
	var from_deck:=Vector2(deck_end.x,dest.y)
	var rig=game.vessel.cargo_rig if game.vessel.cargo_rig else (game.vessel.sloop if game.vessel.sloop else game.vessel.shallop)
	var step_height:=.70 if game.vessel.shallop else .43
	if absf(local.y-game.stow.deck_top(dest.y,dest.x))>step_height or rig.deck_step(from_deck,dest-from_deck,game.vessel.loose).distance_to(dest)>.035:return false
	if game.stow.blocks_walk(from_deck,dest,false) or game.galley.blocks_walk(from_deck,dest) or (hatch_open and on_opening(dest)):return false
	leave_gangway(false,dest)
	return true

# A package can cover part of a landing. Ease along the last tread within
# its real width, never teleport through the stack or out of the stairwell.
func landing_lane()->float:
	if game.sole.clear(lower+Vector2(lane,0)):return lane
	var limit:=stair_lane()
	for i in range(1,ceili(limit*100.)+2):
		for side in [-1.,1.]:
			var x:=clampf(lane+side*.02*i,-limit,limit)
			if game.sole.clear(lower+Vector2(x,0)):return x
	return lane

func step(direction: Vector2,dt: float):
	var axis := Vector2.UP
	var length: float
	if route==GANGWAY:
		var pts := gangway_points()
		length = pts[0].distance_to(pts[1])+pts[1].distance_to(pts[2])
		axis = Vector2.LEFT if game.ashore else Vector2(signf(rail_end.x-deck_end.x),0)
	else:
		length = upper_floor().distance_to(lower_floor())
	var speed := 1.7 if route==STAIRS else 2.55
	if route==GANGWAY:
		var offset:=lane+direction.y*(cos(game.heading-bearing()) if game.ashore else 1.)*speed*dt
		if absf(offset)>HALF_WALK and step_off_side(offset):return
		lane=clampf(offset,-HALF_WALK,HALF_WALK)
	else:
		lane=clampf(lane+direction.x*speed*dt,-stair_lane(),stair_lane())
	var travel := direction.dot(axis)*speed*dt/maxf(.5,length)
	if is_zero_approx(travel):
		return
	if route==STAIRS and travel>0. and progress>.76 and absf(direction.x)<.01:
		lane=move_toward(lane,landing_lane(),dt*speed)
	var next := progress+travel
	if next>0. and next<1.:
		progress=next
		return
	var far := next>=1.
	if (route==GANGWAY and not far) or route==STAIRS:
		var destination := (lower if far else upper)+Vector2(lane,0) if route==STAIRS else deck_end+Vector2(0,lane)
		var approach := Vector2.DOWN if route==STAIRS and far else Vector2.UP if route==STAIRS else Vector2(signf(rail_end.x-deck_end.x),0)
		var blocked:bool=not game.sole.clear(destination) if route==STAIRS and far else game.stow.blocks_walk(destination+approach*.45,destination,false)
		if blocked:
			progress=clampf(next,.02,.98)
			return
	if route==GANGWAY:
		var at:=pier_end+Vector2(0,lane*cos(game.heading-bearing())) if far else deck_end+Vector2(0,lane)
		leave_gangway(far,at)
	else:
		game.below=far
		if far:
			game.below_at=lower+Vector2(lane,0)
		else:
			game.deck=upper+Vector2(lane,0)
	route=FREE

func eye_position() -> Vector3:
	if route==STAIRS:
		var local := upper_floor().lerp(lower_floor(),progress)
		local += Vector3(lane,lerpf(1.57,1.47,progress),0)
		return game.vessel.to_global(local)
	var pts := gangway_points()
	var first := pts[0].distance_to(pts[1])
	var second := pts[1].distance_to(pts[2])
	var distance := (first+second)*progress
	var floor_pos := pts[0].lerp(pts[1],distance/first) if distance<=first else pts[1].lerp(pts[2],(distance-first)/second)
	var offset: Vector3 = (game.vessel.global_basis.z*lane).lerp(Vector3(sin(-bearing()),0,cos(-bearing()))*lane*cos(game.heading-bearing()),progress)
	return floor_pos+offset+Vector3.UP*lerpf(1.57,1.67,progress)

func restore(c: ConfigFile):
	hatch_open = door_rig != null and c.get_value("ship","hatch_open",game.below)
	if door_rig:
		door_rig.hatch_angle = 1.42 if hatch_open else 0.
		door_rig.hatch_target = door_rig.hatch_angle
	route = int(c.get_value("ship","walk_passage",FREE))
	if route not in [STAIRS,GANGWAY] or (route==STAIRS and (not hatch_open or game.ashore)) or (route==GANGWAY and (not game.tied or game.below)) or game.helm:
		route=FREE
	progress = clampf(float(c.get_value("ship","walk_progress",0.)),0.,1.)
	var width := stair_lane() if route==STAIRS else HALF_WALK
	lane = clampf(float(c.get_value("ship","walk_lane",0.)),-width,width)
