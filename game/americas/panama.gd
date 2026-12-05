extends Node3D
# Centres run north to south. Fixtures are built in a local frame looking uphill.
const CX=-7284.
const L=76.
const FILL=211.
const DRAIN=60.
const DOOR=9.
const PACE=1.28
const STARTS=[15120.,16300.,16840.]
const COUNTS=[3,1,2]
const LOW=[0.,16.5,0.]
const RISE=[26./3.,9.5,8.25]
const NAMES=["Gatún","Pedro Miguel","Miraflores"]
const Fleet=preload("res://fleet.gd")
var host
var trips:Dictionary={}
var pilots:Array=[]
var visible_set:Node3D
var sets:Array=[]
var stone
var pale
var wood
var timber
var metal
var rope
var signal_mat
var vessels:Array=[]
var accum:=0.
var preparing:Dictionary={}
func setup(game):
	host=game
	reset()
func reset():
	trips.clear()
	preparing.clear()
	pilots=[{"at":15002.,"sign":1,"type":2,"wait":59.},{"at":15455.,"sign":-1,"type":3,"wait":2.},{"at":17123.,"sign":-1,"type":0,"wait":90.}]
func snapshot():
	return {"trips":trips.duplicate(true),"pilots":pilots.duplicate(true),"preparing":preparing.duplicate(true)}
func restore(s:Dictionary):
	reset()
	trips=s.get("trips",{}).duplicate(true)
	preparing=s.get("preparing",{}).duplicate(true)
	if s.get("pilots",[]).size()==3:pilots=s.pilots.duplicate(true)
func active()->bool:return trips.has(-1)
static func center(z:float)->float:
	return CX+110.*pow(sin(PI*clampf((z-15420.)/775.,0.,1.)),2.)-60.*pow(sin(PI*clampf((z-16445.)/325.,0.,1.)),2.)
static func width(z:float)->float:
	return 35.+150.*pow(sin(PI*clampf((z-15348.)/952.,0.,1.)),2.)+84.*pow(sin(PI*clampf((z-16376.)/464.,0.,1.)),2.)
func surface(p:Vector2)->float:
	if p.y<15120. or p.y>16992. or absf(p.x-center(p.y))>width(p.y)+22.:return 0.
	for f in 3:
		if p.y<STARTS[f] or p.y>STARTS[f]+COUNTS[f]*L:continue
		var dir:=1 if p.x<CX else -1
		var index:=clampi(int((p.y-STARTS[f])/L),0,COUNTS[f]-1)
		return level(f,dir,index)
	return 26. if p.y<16300. else 16.5
func uphill(f:int,d:int)->bool:return (d>0)==(f==0)
func entrance(f:int,d:int)->float:return STARTS[f]+(0. if d>0 else COUNTS[f]*L)
func index_at(f:int,d:int,n:int)->int:return n if d>0 else int(COUNTS[f])-1-n
func height(f:int,d:int,n:int)->float:return LOW[f]+RISE[f]*(n if uphill(f,d) else COUNTS[f]-n)
func ticket(f:int,d:int)->Dictionary:
	for v in trips.values():
		if int(v.f)==f and int(v.d)==d:return v
	return {}
func level(f:int,d:int,i:int)->float:
	var n=index_at(f,d,i)
	var frac=0.
	var v=ticket(f,d)
	if not v.is_empty():
		if n<int(v.n):frac=1.
		elif n==int(v.n):
			if v.phase=="lift":frac=float(v.elapsed)/(FILL if uphill(f,d) else DRAIN)
			elif v.phase in ["outgate","move","finish","hold"]:frac=1.
	else:frac=float(preparing.get(f*3+d,0.))
	return lerpf(height(f,d,n),height(f,d,n+1),clampf(frac,0.,1.))
func opening(f:int,d:int,j:int)->float:
	var v=ticket(f,d)
	if v.is_empty():return 0.
	var step=j if d>0 else int(COUNTS[f])-j
	var t=smoothstep(0.,DOOR,float(v.elapsed))
	if step==int(v.n):
		if v.phase=="entry":return t
		if v.phase=="into":return 1.
		if v.phase=="shut":return 1.-t
	if step==int(v.n)+1:
		if v.phase=="outgate":return t
		if v.phase=="move":return 1.
		if v.phase=="finish":return 1.-t
	return 0.
func blocked(p:Vector2)->bool:
	if absf(p.x-CX)>53.:return false
	for f in 3:
		if p.y>=STARTS[f]-30. and p.y<=STARTS[f]+COUNTS[f]*L+30.:return true
	return false
func near(pos:Vector2)->Vector2i:
	if absf(pos.x-CX)>45.:return Vector2i(-1,0)
	for f in 3:
		for d in [-1,1]:
			var gap:float=(entrance(f,d)-pos.y)*d
			if gap>=29. and gap<=107.:return Vector2i(f,d)
	return Vector2i(-1,0)
func at_entry()->Vector2i:
	if host.ashore or host.tied or host.below:return Vector2i(-1,0)
	var k=near(host.p)
	if k.x>=0 and -cos(host.heading)*k.y<-.35:return Vector2i(-1,0)
	return k
func available(f:int,d:int)->bool:return ticket(f,d).is_empty() and not preparing.has(f*3+d)
func request(id:int,f:int,d:int,p:Vector2,yaw:float)->bool:
	if trips.has(id) or not available(f,d):return false
	var goal=Vector2(CX-11.*d,entrance(f,d)-40.*d)
	trips[id]={"f":f,"d":d,"n":0,"phase":"align","elapsed":0.,"begin":p,"turn":yaw,"align_s":maxf(7.,p.distance_to(goal)/PACE),"p":p,"h":height(f,d,0),"yaw":yaw}
	return true
func release(id:int):
	var v:Dictionary=trips[id]
	preparing[int(v.f)*3+int(v.d)]=1.
	trips.erase(id)
func take()->bool:
	if active():
		if trips[-1].phase=="hold" and host.helm:
			release(-1);host.speed=.25;host.ui.message("Bow line aboard · Raise canvas when ready");host.write_save();return true
		return false
	if not host.helm:return false
	var k=at_entry()
	if k.x<0:return false
	if not request(-1,k.x,k.y,host.p,host.heading):
		host.ui.message("Keeper occupied · Hold outside the gates");return true
	host.helm=false;host.deck=host.helm_position();host.station="";host.sail=0.;host.anchored=false
	host.turn=0.;host.speed=0.;host.push_off_velocity=Vector2.ZERO;host.navigation_remainder=Vector2.ZERO
	host.ui.message("Keeper has your bow line · You are free to walk aboard");host.write_save()
	return true
func notice()->String:
	if active():
		var v:Dictionary=trips[-1]
		if v.phase=="hold":return "Exit landing · F reclaim bow line" if host.helm else "Keeper holding at exit · E at the helm when ready"
		var label="Keeper walking the line"
		if v.phase=="lift":label="Chamber filling" if uphill(v.f,v.d) else "Chamber draining"
		if v.phase in ["entry","shut","outgate","finish"]:label="Gates moving"
		return "%s · %s · %d / %d"%[NAMES[v.f],label,int(v.n)+1,COUNTS[v.f]]
	var k=at_entry()
	if k.x<0 or not host.helm:return ""
	return NAMES[k.x]+(" · F hand bow line to keeper" if available(k.x,k.y) else " · Keeper occupied, hold here")
func advance(v:Dictionary,dt:float):
	var f=int(v.f);var d=int(v.d)
	var yaw=PI if d>0 else 0.
	while dt>.00000001 and v.phase!="hold":
		var n=int(v.n)
		var head=Vector2(CX-11*d,entrance(f,d))
		var step=Vector2(0,d)
		var dock=head+(n+.5)*L*step
		var begin=dock;var goal=dock
		var dur=DOOR
		var next=""
		match str(v.phase):
			"align":begin=v.begin;goal=head-step*40.;dur=v.align_s;next="entry"
			"entry":begin=head-step*40.;goal=begin;next="into"
			"into":begin=head-step*40.;dur=(40.+L*.5)/PACE;next="shut"
			"shut":next="lift"
			"lift":dur=FILL if uphill(f,d) else DRAIN;next="outgate"
			"outgate":next="move"
			"move":
				goal=dock+step*(L if n+1<COUNTS[f] else L*.5+49.)
				dur=goal.distance_to(dock)/PACE;next="shut" if n+1<COUNTS[f] else "finish"
			"finish":begin=dock+step*(L*.5+49.);goal=begin;next="hold"
			_:return
		var spent=minf(dt,dur-v.elapsed);dt-=spent;v.elapsed+=spent
		var t=clampf(v.elapsed/dur,0.,1.)
		v.p=begin.lerp(goal,t)
		v.yaw=lerp_angle(v.turn,yaw,t) if v.phase=="align" else yaw
		var fraction=t if v.phase=="lift" else (1. if v.phase in ["outgate","move","finish"] else 0.)
		v.h=lerpf(height(f,d,n),height(f,d,n+1),fraction)
		if v.elapsed>=dur-.00000001:
			if next=="shut" and v.phase=="move":v.n+=1
			v.phase=next;v.elapsed=0.
func step(dt:float):
	for key in preparing.keys():
		var f=roundi(float(key)/3.);var d=int(key)-f*3
		preparing[key]-=dt/(DRAIN if uphill(f,d) else FILL)
		if preparing[key]<=0.:preparing.erase(key)
	if active():
		var v:Dictionary=trips[-1]
		advance(v,dt)
		host.p=v.p;host.heading=v.yaw;host.speed=PACE if v.phase in ["into","move"] else 0.
		host.sail=0.;host.turn=0.;host.heel=0.;host.anchored=false
	accum+=dt
	if accum<.1:return
	var tick=accum;accum=0.
	for i in pilots.size():
		var boat:Dictionary=pilots[i]
		var d=int(boat.sign)
		if trips.has(i):
			var v:Dictionary=trips[i]
			advance(v,tick);boat.at=v.p.y
			if v.phase=="hold":release(i)
			continue
		if boat.wait>0.:boat.wait-=tick;continue
		var pos=Vector2(center(boat.at)-d*11.,boat.at)
		var k=near(pos)
		if k.x>=0 and k.y==d and absf(entrance(k.x,d)-pos.y)<83.:
			if not active() and host.p.distance_to(pos)<170. and -cos(host.heading)*d>.3:continue
			request(i,k.x,d,pos,PI if d>0 else 0.)
			continue
		boat.at+=d*tick*1.62
		if boat.at>17550. or boat.at<14400.:
			boat.sign=-d;boat.wait=90.;boat.at=clampf(boat.at,14400.,17550.)
func mat(colorstr,tex=null,scale_tex=1.):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(colorstr)
	m.roughness=.86
	if tex:
		m.albedo_texture=tex
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*scale_tex
	return m
func mesh(par,geo,ma,p):
	var m=MeshInstance3D.new();m.mesh=geo;m.material_override=ma;par.add_child(m);m.position=p
	return m
func box(par,x,y,z,w,h,d,m):
	var b=BoxMesh.new();b.size=Vector3(w,h,d)
	return mesh(par,b,m,Vector3(x,y,z))
func rod(par,p,r,h,m):
	var c=CylinderMesh.new();c.top_radius=r;c.bottom_radius=r;c.height=h;c.radial_segments=8;c.rings=1
	return mesh(par,c,m,p)
func beam(par,a,b,r,m):
	var n=box(par,0,0,0,r,r,a.distance_to(b),m)
	n.position=(a+b)*.5;n.basis=Basis.looking_at((b-a).normalized(),Vector3.RIGHT if abs((b-a).normalized().y)>.99 else Vector3.UP)
	return n
func leaf(x,side,s,low,high):
	var g=Node3D.new();world.add_child(g);g.position=Vector3(x,high,-s)
	var h=high-low+2.
	var a=-side*4.59
	box(g,a,-h/2,0,9.18,h,.50,wood)
	for z in [-.31,.31]:
		for k in range(0,ceili(h),2):
			box(g,a,-float(k),z,9.19,.26,.22,timber)
		for j in range(5):box(g,-side*(.21+j*2.19),-h/2,z,.19,h,.19,metal)
		for k in range(0,ceili(h)-2,4):
			beam(g,Vector3(0,-float(k+4),z),Vector3(a*1.96,-float(k),z),.19,timber)
	box(g,a,.06,0,9.19,.14,.93,timber)
	for j in 6:rod(g,Vector3(-side*j*1.81,.48,.32),.032,.91,metal)
	box(g,a,.91,.32,9.18,.05,.05,metal)
	return g
func bollard(x,y,s):
	rod(world,Vector3(x,y+.31,-s),.16,.62,metal)
	rod(world,Vector3(x,y+.61,-s),.22,.1,metal)
func house(x,y,s,j,yaw,scale_f):
	var a=load("res://architecture/02_house"+str(j)+".glb").instantiate()
	world.add_child(a);a.scale=Vector3.ONE*scale_f;a.rotation.y=yaw;a.position=Vector3(x,y,-s)
	box(world,x,y-1.55,-s,7*scale_f,3,7*scale_f,stone)
var world:Node3D
const Lantern=preload("res://weather/lanterns.gd")
func water_material():
	var m=ShaderMaterial.new();m.shader=preload("res://americas/lock_water.gdshader")
	m.set_shader_parameter("ripples",preload("res://art/ocean/Water_N_A.png"));m.set_shader_parameter("foam",preload("res://art/ocean/Foam.png"))
	return m
func lake(a:float,b:float,h:float):
	var surf=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 65:
		var z=lerpf(a,b,j/64.)
		for side in [-1,1]:
			surf.set_normal(Vector3.UP);surf.add_vertex(Vector3(center(z)-CX+side*(width(z)+17.),h,z-a))
		var i=j*2
		if j>0:
			for n in [i-2,i-1,i,i-1,i+1,i]:surf.add_index(n)
	mesh(visible_set,surf.commit(),water_material(),Vector3(CX,0,a)).cast_shadow=0
func site(f:int):
	world=Node3D.new();visible_set.add_child(world)
	var orientation=1 if f==0 else -1
	world.position=Vector3(CX,LOW[f],entrance(f,orientation))
	world.rotation.y=PI if f==0 else 0.
	var fixtures={"root":world,"gates":[],"pools":[],"watches":[],"lamps":Lantern.new(),"sound":[]}
	world.add_child(fixtures.lamps)
	var h=float(RISE[f])
	for n in COUNTS[f]:
		var top=(n+1)*h+1.46
		for x in [-38.,0.,38.]:
			var thick=4. if x==0 else 36.
			box(world,x,top*.5-2.,-(n+.5)*L,thick,top+4.,L,stone)
			box(world,x,top-.06,-(n+.5)*L,thick+.08,.25,L,pale)
			for j in [14.,37.,60.]:bollard(x if x==0 else sign(x)*21.7,top,n*L+j)
		for side in [-1,1]:
			var d=orientation*side
			var index=n if f==0 else COUNTS[f]-n-1
			var plane=PlaneMesh.new();plane.size=Vector2(18.,L)
			var p=mesh(world,plane,water_material(),Vector3(side*11.,n*h,-(n+.5)*L));p.cast_shadow=0
			fixtures.pools.append([p,d,index])
			for j in range(12,75,9):box(world,side*19.85,top-h*.5,-(n*L+j),.27,h+1.,.36,timber)
			for z in [-.27,.27]:rod(world,Vector3(side*19.72,top-h*.5,-(n*L+33.)+z),.043,h+1.,metal)
			for z in ceili(h/.36):box(world,side*19.7,top-z*.36,-(n*L+33.),.065,.055,.58,metal)
			if n+1<COUNTS[f]:
				for j in 32:
					var rise=h*(j+1)/32.
					box(world,side*20.85,top+rise*.5,-(n+1)*L+(31.5-j)*.43,1.48,rise,.435,stone)
			if side>0 or n==0:house(side*26.,top+.1,n*L+6.,(n+f)%2,0,.71)
			rod(world,Vector3(side*23.,top+1.1,-(n*L+23.)),.08,2.2,timber)
			fixtures.lamps.candle_fixture(Vector3(side*23.,top+2.33,-(n*L+23.)))
	for j in range(COUNTS[f]+1):
		for side in [-1,1]:
			var high=minf(COUNTS[f],j+1)*h+1.07
			for wing in [-1,1]:
				var g=leaf(side*11.+wing*9.,wing,j*L,maxi(0,j-1)*h,high)
				fixtures.gates.append([g,orientation*side,j if f==0 else COUNTS[f]-j,wing])
	for side in [-1,1]:
		for end in [0,1]:
			var y=end*h*COUNTS[f]+1.4;var z=27. if end==0 else -L*COUNTS[f]-27.
			box(world,side*21.,y-.23,z,2.6,.45,54.,wood)
			for j in range(-25,26,5):rod(world,Vector3(side*21.,y-1.4,z+j),.21,3.7,timber)
			if end==0:
				for j in 32:
					var rise=h*(j+1)/32.
					box(world,side*20.85,y+rise*.5,(31.5-j)*.43,1.48,rise,.435,timber)
			rod(world,Vector3(side*21.7,y+1.,z),.07,2.,timber)
			fixtures.lamps.candle_fixture(Vector3(side*21.7,y+2.14,z))
		var keeper=preload("res://characters/harbor_actor.gd").new();world.add_child(keeper);keeper.configure("porter","walk",float(side*f))
		var segments=[]
		for j in 6:segments.append(box(world,0,0,0,.053,.053,1.,rope))
		fixtures.watches.append([keeper,segments,side*orientation,side])
		var sound=AudioStreamPlayer3D.new()
		sound.stream=preload("res://assets/bow_wash.wav")
		sound.max_distance=72.;sound.unit_size=14.;sound.volume_db=-7.;world.add_child(sound)
		fixtures.sound.append(sound)
	sets.append(fixtures)
func build():
	visible_set=Node3D.new();add_child(visible_set)
	var img=Image.new();img.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://americas/ashlar.dat"));img.generate_mipmaps()
	var tex=ImageTexture.create_from_image(img)
	stone=mat("f1eee3",tex,.25);pale=mat("dbd8c8",tex,.28)
	wood=mat("e8ca9e",preload("res://art/surfaces/brown_planks_03_diff_1k.jpg"),.24)
	timber=mat("ae9581",preload("res://assets/wood.jpg"),.29);metal=mat("343b3b");rope=mat("c9ab75")
	for f in 3:site(f)
	lake(15348.,16300.,26.);lake(16376.,16840.,16.5)
	for boat in pilots:
		var m=Fleet.new();visible_set.add_child(m);m.build(boat.type,true)
		var lantern=Lantern.new();m.add_child(lantern);lantern.candle_fixture(Vector3(.0,m.deck_height()+1.6,Fleet.LENGTH[boat.type]*.41))
		vessels.append([m,lantern])
func show_keeper(f:int,w:Array,clock:float):
	var keeper=w[0];var side:int=w[3]
	var v=ticket(f,w[2])
	var length:float=COUNTS[f]*L
	var axis=1 if f==0 else -1
	var u=-32. if side==1 else length+31.
	var connected=not v.is_empty()
	if connected:u=clampf((v.p.y-entrance(f,axis))*axis+side*16.,-52.,length+52.)
	var top=1.5
	for n in COUNTS[f]:top+=RISE[f]*clampf((u-n*L+13.76)/13.76,0.,1.)
	keeper.duty="walk" if connected and v.phase in ["align","move","into"] else "watch"
	keeper.position=Vector3(side*20.85,top,-u)
	keeper.update_actor(clock,host.eye.global_position)
	keeper.position=Vector3(side*20.85,top,-u);keeper.rotation.y=PI if side==1 else 0.
	var end:Vector3=keeper.position+Vector3(-side*.28,1.02,0)
	if connected:
		var id: int=trips.find_key(v)
		var kind:int=host.econ.hull if id==-1 else pilots[id].type
		var dir=Vector3(sin(v.yaw),0,-cos(v.yaw))
		var bow=Vector3(v.p.x,v.h+1.42,v.p.y)+dir*Fleet.LENGTH[kind]*.38
		end=sets[f].root.transform.affine_inverse()*bow
	var a:Vector3=keeper.position+Vector3(-side*.28,1.02,0)
	for j in 6:
		var m=w[1][j];m.visible=connected
		if connected:
			var p=a.lerp(end,float(j)/6.)-Vector3.UP*.40*sin(PI*j/6.)
			var q=a.lerp(end,float(j+1)/6.)-Vector3.UP*.40*sin(PI*(j+1)/6.)
			m.position=(p+q)*.5;m.basis=Basis.looking_at((q-p).normalized());m.scale=Vector3(1.,1.,p.distance_to(q)*1.008)
func draw(at:Vector2,clock:float,dt:float):
	if absf(at.x-CX)>1600 or at.y<13700. or at.y>18400.:
		if visible_set:visible_set.queue_free();visible_set=null;sets.clear();vessels.clear()
		return
	if not visible_set:build()
	var solar:float=host.weather.sky(at,clock).sun.y
	for f in 3:
		var fx:Dictionary=sets[f]
		for row in fx.gates:
			# Meeting stiles touch at the surveyed water boundary.
			row[0].rotation.y=-float(row[3])*lerpf(0.,1.56,opening(f,row[1],row[2]))
		for row in fx.pools:
			var v=ticket(f,row[1]);var fill=0.
			if not v.is_empty() and v.phase=="lift" and index_at(f,row[1],row[2])==int(v.n):
				fill=sin(PI*v.elapsed/(FILL if uphill(f,v.d) else DRAIN))
			row[0].position.y=level(f,row[1],row[2])-LOW[f]+.025
			row[0].material_override.set_shader_parameter("churn",fill)
		for j in 2:
			var w=fx.watches[j];show_keeper(f,w,clock)
			var v=ticket(f,w[2]);var sound=fx.sound[j]
			if not host.muted and not v.is_empty() and v.phase=="lift":
				sound.position=w[0].position
				if not sound.playing:sound.play()
			elif sound.playing:sound.stop()
		fx.lamps.illumination(solar,clock)
	for i in pilots.size():
		var a:Dictionary=pilots[i];var m=vessels[i][0]
		var pos=Vector2(center(a.at)-11.*a.sign,a.at)
		var h=surface(pos)
		var yaw=atan2((center(a.at+1.)-center(a.at-1.))*a.sign,-2.*a.sign)
		if trips.has(i):pos=trips[i].p;h=trips[i].h;yaw=trips[i].yaw
		var goal=Vector3(pos.x,h,pos.y)
		m.position=m.position.lerp(goal,1.-exp(-dt*13.)) if goal.distance_to(m.position)<2. else goal
		m.rotation.y=-yaw
		m.animate(dt,.26,1.7,.10 if trips.has(i) or a.wait>0. else .58,clock)
		vessels[i][1].illumination(solar,clock)
