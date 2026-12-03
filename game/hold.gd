extends Node3D
var lumber:=StandardMaterial3D.new()
var frame:=StandardMaterial3D.new()
var iron:=StandardMaterial3D.new()
var woodbox:BoxMesh
var occupied:=Node3D.new()
var width=3.
var length=6.
var sig=""
func piece(point:Vector3,extent:Vector3,material:Material,tilt=0.):
	var b=MeshInstance3D.new();var mesh=BoxMesh.new();mesh.size=extent;mesh.material=material;b.mesh=mesh;b.layers=2;b.position=point;b.rotation.z=tilt;add_child(b);return b
func build(beam:float,loa:float,detailed:=false):
	width=maxf(2.55,beam*.78);length=maxf(5.,loa*.57)
	if detailed:
		var shell=preload("res://art/sloop/sloop_hold.glb").instantiate()
		# Fit the lining beneath the real deck. At its authored height the ceiling
		# rose through the planking whenever the hatch made layer 2 visible.
		shell.scale.y=.87
		add_child(shell)
		for part in shell.find_children("*","MeshInstance3D",true,false):part.layers=2
		var lantern:=OmniLight3D.new()
		lantern.position=Vector3(.24,1.82*.87,.63)
		lantern.light_cull_mask=2;lantern.light_color=Color("#ffcf94")
		lantern.light_energy=1.27;lantern.omni_range=7.
		add_child(lantern)
		add_child(occupied)
		return
	lumber.albedo_texture=preload("res://assets/deck.jpg");lumber.uv1_triplanar=true;lumber.uv1_scale=Vector3.ONE*.72;lumber.albedo_color=Color("#a48c6a");lumber.roughness=.83
	frame.albedo_texture=preload("res://assets/wood.jpg");frame.uv1_triplanar=true;frame.albedo_color=Color("#897151")
	iron.albedo_color=Color("#302e2a")
	piece(Vector3(0,-.1,0),Vector3(width,.2,length),lumber);piece(Vector3(0,2.19,0),Vector3(width+.1,.15,length+.1),lumber)
	for side in [-1,1]:
		piece(Vector3(side*width*.49,1.05,0),Vector3(.15,2.36,length),lumber,side*.047)
		piece(Vector3(0,1.0,side*length*.50),Vector3(width,2.4,.15),lumber)
	for j in range(maxi(4,int(length/1.2))):
		var z=lerpf(-length*.46,length*.46,j/float(maxi(4,int(length/1.2))-1))
		for side in [-1,1]:piece(Vector3(side*(width*.5-.14),1.02,z),Vector3(.15,2.18,.14),frame,side*.06)
		piece(Vector3(0,2.03,z),Vector3(width,.18,.18),frame)
	for side in [-1,1]:piece(Vector3(side*.31,1.,length*.42),Vector3(.07,2.06,.08),frame)
	for j in 7:piece(Vector3(0,.15+j*.285,length*.42),Vector3(.68,.065,.09),frame)
	var lamp=OmniLight3D.new();lamp.light_cull_mask=2;lamp.light_color=Color("#ffcf93");lamp.omni_range=length+2.;lamp.light_energy=1.65;lamp.position=Vector3(width*.16,1.88,length*.11);add_child(lamp)
	var glow=StandardMaterial3D.new();glow.emission_enabled=true;glow.emission=Color("#ffd497");glow.albedo_color=Color("#fff0c9");piece(lamp.position,Vector3(.12,.20,.12),glow);piece(lamp.position+Vector3.UP*.13,Vector3(.22,.07,.22),iron)
	add_child(occupied)
func contents(lots:Array,goods:Dictionary,ports:Array):
	var key=""
	for l in lots:key+=str([l.id,l.aboard])
	if key==sig:return
	sig=key
	for obj in occupied.get_children():occupied.remove_child(obj);obj.queue_free()
	var idx=0;var rows=maxi(2,int((length-1.2)/.9))
	for l in lots:
		for j in mini(l.aboard,maxi(0,rows*4-idx)):
			var cask=goods.get(l.good,["Barrel" if l.good in ["Cooper’s empties","Ship’s stores"] else "Crate"])[0]=="Barrel"
			var obj=(preload("res://assets/cask.glb") if cask else preload("res://assets/wooden_crate_01.glb")).instantiate()
			occupied.add_child(obj);var side=1 if idx%2 else -1
			obj.position=Vector3(side*(width*.5-.61),floori(idx/float(2*rows))*.78,-length*.39+(floori(idx/2.)%rows)*.9)
			obj.scale=Vector3.ONE*.82
			for mi in obj.find_children("*","MeshInstance3D",true,false):mi.layers=2
			var l3=Label3D.new();l3.layers=2;l3.font=preload("res://assets/title.ttf");l3.text=str(l.good).to_upper()+"\n"+("PRIVATE" if l.private else str(ports[l.dest].name).to_upper());l3.font_size=36;l3.pixel_size=.0029;l3.modulate=Color("#ead9ad");l3.position=Vector3(-side*.34,.5,0);l3.rotation.y=-side*PI/2;obj.add_child(l3);idx+=1
