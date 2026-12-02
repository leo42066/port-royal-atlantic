extends Node3D
## Paths use vessel coordinates. The pier endpoint stays on the fixed wharf.
enum { FREE, GANGWAY, STAIRS }
const HALF_WALK := 0.40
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
	ramp_z = -game.stow.length * .24
	door_rig = game.vessel.cargo_rig if game.vessel.cargo_rig else game.vessel.sloop
	if not door_rig:
		stairs.hide()
		return
	var hinges: Array = door_rig.hatch_hinges if game.vessel.sloop else door_rig.covers
	for hinge in hinges:
		for child in hinge.get_children():
			if child is MeshInstance3D:
				leaves.append(child)
	var mid: Vector3 = game.vessel.to_local((hinges[0].global_position + hinges[1].global_position) * .5)
	hatch_center = Vector2(mid.x,mid.z)
	var aft_lip := 1.05 if game.vessel.sloop else 1.29 if game.vessel.ketch else 1.83
	if game.vessel.ocean_rig:
		aft_lip *= float(door_rig.scale.z)
	upper = hatch_center + Vector2(.15,aft_lip)
	lower = hatch_center + Vector2(.15,-aft_lip * .60)
	var top: Vector3 = upper_floor()
	var bottom: Vector3 = lower_floor()
	var count := maxi(5,ceili((top.y-bottom.y)/.24))
	var tread_depth := absf(top.z-bottom.z)/count
	for i in count:
		var step := plank(stairs)
		step.scale = Vector3(.58,.065,tread_depth+.025)
		step.position = bottom.lerp(top,(float(i)+.5)/count)-Vector3.UP*.0325
	for side in [-1.,1.]:
		var stringer := plank(stairs)
		var offset := Vector3(side*.255,-.10,0)
		span(stringer,bottom+offset,top+offset,.055,.13)
	stairs.hide()
	var half_span:float = absf(hinges[0].position.x)
	if game.vessel.ocean_rig:
		half_span *= float(door_rig.scale.x)
	opening_half = Vector2(half_span,aft_lip-.12)
	game.ocean.water_mat.set_shader_parameter("cargo_opening",Vector4(hatch_center.x,hatch_center.y,half_span+.30,aft_lip+.30))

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
	var rail_y: float = game.stow.deck_top(rail_end.y,rail_end.x)+(.94 if game.vessel.shallop else .72)
	var rail: Vector3 = game.vessel.to_global(Vector3(rail_end.x,rail_y,rail_end.y))
	var dock: Vector2 = game.atlas.at(game.last_port,pier_end)
	return PackedVector3Array([inner,rail,Vector3(dock.x,1.46,dock.y)])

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
	var width := .24 if kind==STAIRS else HALF_WALK
	lane = clampf(offset,-width,width)
	if game.angling.equipped:
		game.angling.put_away(false)

# Enter from the approach side only. Walking across an endpoint or stepping
# away from it doesn't put someone onto the plank.
func crosses(old: Vector2,delta: Vector2,mouth: Vector2,along: Vector2,reach: float) -> bool:
	var distance := (old-mouth).dot(along)
	return delta.dot(along)>.00001 and distance >= -reach and distance <= .23 and distance+delta.dot(along)>=-.025 and absf((old+delta-mouth).dot(along.orthogonal())) <= HALF_WALK

func try_enter(delta: Vector2) -> bool:
	if route!=FREE or game.in_aft_cabin():
		return false
	if game.tied and not game.below:
		if game.ashore:
			if crosses(game.foot,delta,pier_end,Vector2.RIGHT,.30):
				start(GANGWAY,1.,(game.foot.y-pier_end.y)*cos(game.heading-bearing()))
				return true
		else:
			var side := signf(rail_end.x-deck_end.x)
			if crosses(game.deck,delta,deck_end,Vector2(side,0),.30):
				start(GANGWAY,0.,game.deck.y-ramp_z)
				return true
	if hatch_open and not game.ashore and door_rig.hatch_angle > 1.15:
		var point: Vector2 = game.below_at if game.below else game.deck
		var mouth := lower if game.below else upper
		var direction := Vector2.DOWN if game.below else Vector2.UP
		if crosses(point,delta,mouth,direction,.30):
			start(STAIRS,1. if game.below else 0.,point.x-mouth.x)
			return true
	return false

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
	var travel := direction.dot(axis)*speed*dt/maxf(.5,length)
	if is_zero_approx(travel):
		return
	var next := progress+travel
	if next>0. and next<1.:
		progress=next
		return
	var far := next>=1.
	if (route==GANGWAY and not far) or route==STAIRS:
		var destination := (lower if far else upper)+Vector2(lane,0) if route==STAIRS else deck_end+Vector2(0,lane)
		var approach := Vector2.DOWN if route==STAIRS and far else Vector2.UP if route==STAIRS else Vector2(signf(rail_end.x-deck_end.x),0)
		if game.stow.blocks_walk(destination+approach*.45,destination,route==STAIRS and far):
			progress=clampf(next,.02,.98)
			return
	if route==GANGWAY:
		var old_bearing: float = bearing() if game.ashore else game.heading
		game.ashore=far
		game.yaw=wrapf(game.yaw+old_bearing-(bearing() if far else game.heading),-PI,PI)
		if far:
			game.foot=pier_end+Vector2(0,lane*cos(game.heading-bearing()))
		else:
			game.deck=deck_end+Vector2(0,lane)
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
	lane = clampf(float(c.get_value("ship","walk_lane",0.)),-HALF_WALK,HALF_WALK)
