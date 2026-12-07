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
var line:=MeshInstance3D.new()
var coil:=MeshInstance3D.new()
var line_material:=ShaderMaterial.new()
var iron:=StandardMaterial3D.new()
const REACH=27.
# Sweep a circular section down a continuous path. UV.y measures metres along the cord.
func tube(points:PackedVector3Array,radii:PackedFloat32Array,sides:int)->ArrayMesh:
	var pos:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var distance:=0.
	var side:=Vector3.RIGHT
	for i in points.size():
		var axis:=points[ maxi(i-1,0) ].direction_to(points[mini(i+1,points.size()-1)])
		side=(side-axis*axis.dot(side)).normalized()
		if side.length_squared()<.5:side=axis.cross(Vector3.FORWARD).normalized()
		var across:=axis.cross(side)
		if i>0:distance+=points[i].distance_to(points[i-1])
		for j in sides+1:
			var theta:=float(j)*TAU/sides
			var n:=side*cos(theta)+across*sin(theta)
			pos.append(points[i]+n*radii[i])
			normals.append(n)
			uv.append(Vector2(float(j)/sides,distance))
			if i>0 and j<sides:
				var k:=i*(sides+1)+j
				var prev:=k-sides-1
				indices.append_array([prev,k,prev+1,k,k+1,prev+1])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func sweep(parent:Node3D,points:PackedVector3Array,radii:PackedFloat32Array,material:Material):
	var piece:=MeshInstance3D.new()
	piece.mesh=tube(points,radii,12)
	piece.material_override=material
	parent.add_child(piece)

func setup(owner_deck):
	deck=owner_deck
	game=deck.game
	add_child(head)
	add_child(line)
	add_child(coil)
	hide()
	iron.albedo_color=Color("#504943")
	iron.metallic=.83
	iron.roughness=.48
	var points:=PackedVector3Array([Vector3.ZERO,Vector3(0,.05,0),Vector3(-.006,.17,0)])
	var radii:=PackedFloat32Array([.012,.015,.014])
	for i in 25:
		var t:=float(i)/24.
		var angle:=t*PI*1.46
		points.append(Vector3(-.006+.064*(1.-cos(angle)),.178+.064*sin(angle),.01*t*t))
		radii.append(lerpf(.014,.0015,pow(t,2.8)))
	sweep(head,points,radii,iron)
	points.clear()
	radii.clear()
	for i in 33:
		var a:=TAU*i/32.
		points.append(Vector3(.025*sin(a),-.023+.026*cos(a),0))
		radii.append(.008)
	sweep(head,points,radii,iron)
	var rope:=ShaderMaterial.new()
	rope.shader=preload("res://art/field/salvage_hemp.gdshader")
	points.clear()
	radii.clear()
	for i in 145:
		var a:=TAU*i/36.
		points.append(Vector3(.069*(cos(a)-1.),.098*sin(a),float(i)*.00039))
		radii.append(.0069)
	coil.mesh=tube(points,radii,10)
	coil.material_override=rope
	line_material.shader=rope.shader
	points.clear()
	radii.clear()
	for i in 33:
		points.append(Vector3(0,float(i)/32.,0))
		radii.append(.007)
	line.mesh=tube(points,radii,8)
	line.material_override=line_material
	line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.extra_cull_margin=REACH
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
	coil.global_basis=game.eye.global_basis
	coil.position=start
	if mode=="hand":
		head.global_basis=game.eye.global_basis
		tip=start+head.basis*Vector3(.018,-.073,0)
	else:
		head.basis=Basis(Quaternion(Vector3.UP,velocity.normalized())) if mode=="flight" and velocity.length_squared()>.01 else Basis.IDENTITY
	head.position=tip
	var end:=tip+head.basis*Vector3(0,-.042,0)
	var span:=end-start
	var length:=maxf(.001,span.length())
	line.transform=Transform3D(Basis(Quaternion(Vector3.UP,span/length)),start) if length>.001 else Transform3D(Basis.IDENTITY,start)
	var sag:=minf(1.5,length*(.013 if hauling else .06))
	line_material.set_shader_parameter("paid_length",length)
	line_material.set_shader_parameter("down_local",line.basis.inverse()*Vector3.DOWN*sag)
func hint()->String:
	return ("Barrel hooked · Hold left to haul" if mode=="caught" else "Aim at barrel · Left to throw" if mode=="hand" else "Hold left to retrieve")+" · Right to stow"
