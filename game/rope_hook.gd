extends Node3D
# Points live in chart space (parent is translated on origin shifts).
var deck
var game
var equipped:=false
var mode:="hand"
var hauling:=false
var tip:=Vector3.ZERO
var velocity:=Vector3.ZERO
var head:=Node3D.new()
var line:Array[MeshInstance3D]=[]
var hemp:=StandardMaterial3D.new()
var iron:=StandardMaterial3D.new()
const REACH=27.
func segment(parent_node:Node3D,radius:float,mat:Material)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius;mesh.bottom_radius=radius;mesh.radial_segments=8;mesh.rings=1;mesh.height=1.
	piece.mesh=mesh;piece.material_override=mat;piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(piece);return piece
func join(piece:MeshInstance3D,a:Vector3,b:Vector3):
	var d:=b-a
	if d.length()<.0001:piece.hide();return
	piece.show()
	piece.transform=Transform3D(Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(1,d.length(),1)),(a+b)*.5)
func setup(owner_deck):
	deck=owner_deck;game=deck.game
	add_child(head);hide()
	hemp.albedo_color=Color(.62,.46,.26);iron.albedo_color=Color(.29,.27,.24);iron.metallic=.63
	for i in 12:line.append(segment(self,.009,hemp))
	join(segment(head,.013,iron),Vector3.ZERO,Vector3(0,.21,0))
	var prev:=Vector3(0,.21,0)
	for i in range(1,10):
		var phi:=i*PI*.125
		var next:=Vector3(.058*(1.-cos(phi)),.21+.058*sin(phi),0)
		join(segment(head,.012,iron),prev,next);prev=next
	join(segment(head,.017,hemp),Vector3(0,-.04,0),Vector3(0,.055,0))
func reset():
	equipped=false;mode="hand";hauling=false;hide()
func ready_to_use()->bool:
	return deck.free_deck() and game.econ.gear.get("hook",false) and game.econ.carry_id=="" and not game.angling.equipped and not game.in_aft_cabin()
func hand()->Vector3:return game.eye.to_global(Vector3(.22,-.23,-.46))+game.chart_origin
func water(point:Vector3)->float:return game.ocean.wave(Vector2(point.x,point.z),game.clock,game.storm)
func barrel()->Vector3:
	var at:Vector2=game.econ.drift.at
	var b:=Vector3(at.x,0,at.y);b.y=water(b)+.14;return b
func launch():
	tip=hand();mode="flight";hauling=true
	var aim:Vector3=-game.eye.global_basis.z
	var start:Vector3=game.eye.global_position+game.chart_origin
	var range_m:=clampf(start.y/maxf(.07,-aim.y),2.,22.)
	var end:=start+aim*range_m
	end.y=water(end)
	if not game.econ.drift.is_empty():
		var b:=barrel();var delta:=b-start
		if delta.length()<23. and aim.dot(delta.normalized())>.995:end=b
	var flight:=clampf(end.distance_to(tip)/14.,.42,1.48)
	velocity=(end-tip)/flight+Vector3.UP*(4.905*flight)
func input(event:InputEvent)->bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_K and deck.free_deck():
		if equipped:reset()
		elif ready_to_use():equipped=true;show()
		else:game.ui.message("Buy a rope hook at Provisions. Free your hands on deck to use it.")
		return true
	if not equipped:return false
	if not ready_to_use():reset();return false
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and mode=="hand":launch()
			else:hauling=event.pressed
			return true
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed:reset()
			return true
	return false
func step(dt:float):
	if not equipped:return
	if not ready_to_use():reset();return
	if mode=="hand":return
	var start:=hand()
	var have:bool=not game.econ.drift.is_empty()
	if mode=="flight":
		tip+=velocity*dt-Vector3.UP*(4.905*dt*dt);velocity.y-=9.81*dt
		if have and tip.distance_to(barrel())<1.05:mode="caught"
		elif tip.y<=water(tip):mode="wet"
	elif mode=="wet":
		if hauling:tip=tip.move_toward(Vector3(start.x,tip.y,start.z),6.*dt)
		tip.y=water(tip)
		if have and tip.distance_to(barrel())<.95:mode="caught"
		elif Vector2(tip.x-start.x,tip.z-start.z).length()<1.:mode="hand"
	if mode=="caught":
		if not have:mode="hand";return
		var target:=Vector2(start.x,start.z)
		var at:Vector2=game.econ.drift.at
		if hauling:
			at=at.move_toward(target,6.2*dt);game.econ.drift.at=at
			if at.distance_to(target)<2.0:
				game.ui.message(deck.recover(true));reset();game.write_save();return
		tip=barrel()
	if start.distance_to(tip)>REACH:
		mode="hand";hauling=false;game.ui.message("Line slipped free · Cast again")
func draw():
	if not equipped:return
	if not ready_to_use():reset();return
	var start:=hand()
	if mode=="hand":tip=start+Vector3.DOWN*.05
	head.position=tip
	var prev:=start
	for i in line.size():
		var u:=(i+1.)/line.size()
		var b:=start.lerp(tip,u)-Vector3.UP*minf(1.5,start.distance_to(tip)*(.013 if hauling else .06))*4.*u*(1.-u)
		join(line[i],prev,b);prev=b
func hint()->String:
	return ("Barrel hooked · Hold left to haul" if mode=="caught" else "Aim at barrel · Left to throw" if mode=="hand" else "Hold left to retrieve")+" · Right to stow"
