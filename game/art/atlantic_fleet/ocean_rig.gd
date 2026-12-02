extends "res://art/merchant/merchant_rig.gd"
const PLANS=preload("res://art/atlantic_fleet/ships.json")
var kind:String
var spec:Dictionary
var forestay_flag:MeshInstance3D
func configure(ship:String):
	kind=ship;spec=PLANS.data[ship]
	scale=Vector3(spec.unit[0],spec.unit[1],spec.unit[2])
	cut_plan=cut_plan.duplicate();pivot_plan=pivot_plan.duplicate();sail_size=sail_size.duplicate()
	if kind=="fluyt":
		for i in [0,1,2,3]:sail_size[i].x*=.87
	if kind!="fluyt":
		cut_plan.append(1);pivot_plan.append(Vector3(0,24.68,.24));sail_size.append(Vector3(.89,1.02,.90))
	if kind=="escort":
		cut_plan.append(1);pivot_plan.append(Vector3(0,21.76,-6.41));sail_size.append(Vector3(.76,1.00,.85))
func hull_scene()->PackedScene:return load("res://art/atlantic_fleet/"+kind+"_structure.glb")
func sheet_yard(i:int)->int:return 3 if i==6 else (1 if i==7 else i-1)
func cloth_texture(i:int,material:StandardMaterial3D)->Texture2D:
	if kind=="galleon" and i==2 and material.resource_name.ends_with("linen"):
		return preload("res://art/atlantic_fleet/burgundy_course.jpg")
	return material.albedo_texture
func fitting(p:Vector3)->Vector3:
	var upper=lerpf(spec.deck_beam,spec.stern_beam,smoothstep(5.,11.65,p.z))
	var width=lerpf(spec.belly,upper,smoothstep(-.62,2.12,p.y));width=lerpf(width,1.,smoothstep(5.6,11.6,p.y))
	var rise=spec.lift_aft*smoothstep(7.55,11.32,p.z)+spec.lift_bow*smoothstep(7.65,11.60,-p.z)
	var y=(p.y*spec.keel if p.y<0. else p.y)+rise*smoothstep(-.65,1.88,p.y)*(1.-smoothstep(5.6,12.,p.y))
	return Vector3(p.x*width,y,p.z-spec.round*smoothstep(6.8,11.79,p.z)*pow(p.x/2.52,2)*smoothstep(-.7,1.6,p.y))
func build():
	super.build()
	for i in range(6,cut_plan.size()):
		var top=pivot_plan[i]+Vector3.UP*.97;var foot=pivot_plan[sheet_yard(i)]+Vector3.UP*.02
		var shaft=CylinderMesh.new();shaft.top_radius=.035;shaft.bottom_radius=.077;shaft.height=(top-foot).length();shaft.radial_segments=16;shaft.rings=0
		var oak=StandardMaterial3D.new();oak.albedo_texture=preload("res://art/merchant/merchant_structure_quartered_oak.jpg");oak.albedo_color=Color("#ad8e62")
		shaft.material=oak;var pole=MeshInstance3D.new();pole.mesh=shaft;add_child(pole);pole.position=(top+foot)*.5
		pole.quaternion=Quaternion(Vector3.UP,(top-foot).normalized())
	var flag_top=Vector3(0,22.24,.45) if kind=="fluyt" else Vector3(0,25.62,.24)
	forestay_flag=preload("res://art/atlantic_fleet/ensign.gd").new();add_child(forestay_flag);forestay_flag.setup(kind,flag_top)
func animate(dt:float,trim:float,wind:float,hoist:float,time:float,helm:float):
	super.animate(dt,trim,wind,hoist,time,helm)
	if forestay_flag:forestay_flag.fly(wind,time)
func canonical_height(p:Vector2,cabin:bool)->float:
	var y=2.15+.34*pow(maxf(-p.y,0.)/12.,3)+.10*pow(maxf(p.y,0.)/12.,2)-.008*p.x*p.x
	if not cabin:
		if p.y>=5.:y+=2.23
		elif absf(absf(p.x)-2.62)<.51:y+=2.23*clampf((p.y-2.30)/2.7,0.,1.)
	return y
func deck_point(p:Vector2,cabin:bool)->Vector2:
	var b=fitting(Vector3(p.x,canonical_height(p,cabin),p.y))*scale
	return Vector2(b.x,b.z)
func inverse_deck(real_point:Vector2)->Vector2:
	var x=real_point.x/scale.x;var z=real_point.y/scale.z;var p=Vector2(x,z)
	for i in 4:
		var hi=lerpf(spec.deck_beam,spec.stern_beam,smoothstep(5.,11.65,p.y))
		p.x=x/hi;p.y=z+spec.round*smoothstep(6.8,11.79,p.y)*pow(p.x/2.52,2)
	return p
func deck_y(z:float,x:float)->float:
	var p=inverse_deck(Vector2(x,z))
	return fitting(Vector3(p.x,canonical_height(p,in_cabin),p.y)).y*scale.y
func restore_footing(saved:Vector2)->Vector2:
	return deck_point(super.restore_footing(inverse_deck(saved)),in_cabin)
func deck_step(point:Vector2,delta:Vector2,cargo:Node3D)->Vector2:
	var a=inverse_deck(point);var step=inverse_deck(point+delta)-a
	return deck_point(super.deck_step(a,step,cargo),in_cabin)
func obstructed(p:Vector2)->bool:
	if in_cabin and kind=="fluyt" and Rect2(-2.11,5.87,.98,.65).has_point(p):return true
	if in_cabin and kind=="escort" and Rect2(1.13,6.15,1.18,.88).has_point(p):return true
	if kind=="fluyt" and p.distance_to(Vector2(-2.01,-2.25))<.35:return true
	return super.obstructed(p)
