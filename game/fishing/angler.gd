extends Node3D
const Weight = preload("res://ui/weight.gd")
const Catalog=preload("res://fishing/catalog.gd")
var sim=preload("res://fishing/fight.gd").new()
var keys=preload("res://fishing/bindings.gd").new()
var tackle=preload("res://fishing/tackle.gd").new()
var game
var equipped:=false
var pulling:=false
var suppress_zoom:=false
var panel:PanelContainer
var strain_label:Label
var distance_label:Label
var strain_bar:ProgressBar
var distance_bar:ProgressBar
var strain_style:StyleBoxFlat

const Bridge=preload("res://ui/bridge.gd")
func setup(owner_game):
	game=owner_game;keys.setup(game)
	Gear.mount()
	game.ui.hud.add_child(catch_icon);catch_icon.hide();catch_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	catch_icon.set_anchors_preset(Control.PRESET_CENTER);catch_icon.size=Vector2(170,91);catch_icon.offset_left=-85;catch_icon.offset_right=85;catch_icon.offset_top=-166;catch_icon.offset_bottom=-75;catch_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(tackle);tackle.setup()
	panel=Bridge.rail(game.ui.hud,13.,8.)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_right=-11.;panel.offset_top=10.;panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	panel.custom_minimum_size.x=276.
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",4);panel.add_child(col)
	for i in 2:
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",10);col.add_child(row)
		Bridge.icon(row,"hook" if i==0 else "reel",30.)
		var detail:=VBoxContainer.new();row.add_child(detail);detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		detail.add_theme_constant_override("separation",2)
		var caption:=Bridge.text(detail,"",15)
		var bar:=Bridge.meter(detail,Color("#4ad622") if i==0 else Color("#16adf2"),10.)
		if i==0:
			strain_label=caption;strain_bar=bar;strain_style=strain_bar.get_theme_stylebox("fill")
		else:distance_label=caption;distance_bar=bar
	panel.hide()

func blocker() -> String:
	if game.passage.route!=game.passage.FREE:return "Finish crossing before fishing."
	if carried().is_empty():return "No carried rod. Visit the fishing shop or approach a mounted rod."
	if game.econ.carry_id!="":return "Set down the package before fishing."
	if game.ashore:
		var port=game.ocean.harbors.get(game.last_port)
		if not port or port.room_at(game.foot)!="":return "Take the pole outside to the water."
	elif game.below or game.in_aft_cabin():return "Step onto the open deck to fish."
	elif game.station!="":return "Secure the sail line before fishing."
	return ""

const Gear=preload("res://fishing/gear.gd")
const Rail=preload("res://fishing/rail.gd")
const Method=preload("res://fishing/presentation.gd")
var bag:Dictionary={}
var mode:=false
var charging:=-1.
var lifting:=false
var fast:=false
var direction:=0.
var twitch:=false
var current_target:Dictionary={}
var views:Dictionary={}
var mounts:Dictionary={}
var next_check:=0.
var catch_icon:=TextureRect.new()

func saved_equipment():
	for view in views.values():view.queue_free()
	views.clear()
	for m in mounts.values():m.queue_free()
	mounts.clear()
	bag=Gear.inventory(game.econ)
	mode=bag.mode
	reset_input()
	select(bag.selected)
	panel.hide();catch_icon.hide()
	current_target={};next_check=0.

func reset_input():
	pulling=false;lifting=false;fast=false;suppress_zoom=false;charging=-1.;direction=0.;twitch=false

func carried()->Array:
	var ids:=[]
	for i in bag.get("rods",[]).size():
		var s:Dictionary=bag.rods[i]
		if s.holder<0 and (not s.starter or game.econ.gear.pole):ids.append(i)
	return ids

func hand()->Dictionary:
	return bag.rods[bag.selected] if equipped else {}

func select(i:int):
	reset_input()
	bag.selected=i if i in carried() else -1
	equipped=bag.selected>=0
	if equipped:
		game.frost.put_away();game.mount_lamps.cancel();game.sea_work.hook.reset()
	game.econ.gear.pole_out=equipped
	game.econ.rod=hand().cast if equipped else {}
	game.inventory.next_hud_ms=0

func busy()->bool:
	return equipped and not hand().cast.is_empty()

func put_away(persist:=true):
	if busy():
		game.ui.message("Reel in or mount the rod before switching.");return
	select(-1)
	if persist:game.write_save()

func toggle():
	if busy():put_away();return
	if mode:
		select(-1);mode=false
	else:
		mode=true
		if blocker()=="":select(carried()[0])
	bag.mode=mode
	game.inventory.next_hud_ms=0
	game.ui.message("Fishing mode · 1–5 choose rod · E at rail" if mode else "Normal mode")
	game.write_save()

func rail_use(target:Dictionary):
	if target.has("point"):
		if Gear.count(game.econ,"RailHolder")<=0:game.ui.message("Purchase a rod holder at Provisions.");return
		Gear.adjust(game.econ,"RailHolder",-1)
		bag.mounts.append(target.point);target={"index":bag.mounts.size()-1}
	var i:int=target.index
	var other:=Rail.occupant(bag,i)
	if other>=0:
		if busy():game.ui.message("Mount or retrieve your current line first.");return
		bag.rods[other].holder=-1;select(other)
	elif equipped:
		hand().holder=i;select(-1)
	else:
		bag.mounts.remove_at(i)
		for s in bag.rods:
			if s.holder>i:s.holder-=1
		Gear.adjust(game.econ,"RailHolder",1)
		for m in mounts.values():m.queue_free()
		mounts.clear()
	current_target={};next_check=0.
	game.write_save()

func input(e:InputEvent)->bool:
	if game.page=="fish_keys":return keys.capture(e)
	if not game.active or game.page!="":reset_input();return false
	if e is InputEventKey and e.echo:return false
	if e.is_action_pressed(keys.MODE):toggle();return true
	if e.is_action_pressed(keys.EQUIP):
		if equipped:put_away()
		elif mode and blocker()=="":select(carried()[0])
		else:toggle()
		return true
	if not mode:return false
	if e is InputEventKey and e.pressed and e.physical_keycode>=KEY_1 and e.physical_keycode<=KEY_9:
		var i:int=e.physical_keycode-KEY_1
		if busy():game.ui.message("Retrieve or mount the current rod.")
		elif blocker()!="":game.ui.message(blocker())
		elif i<carried().size():select(carried()[i])
		return true
	if e.is_action_pressed(keys.MOUNT):
		var target:=Rail.nearby(game,bag)
		if not target.is_empty():rail_use(target);return true
	if not equipped:return false
	var s:=hand()
	var phase:String=s.cast.get("phase","")
	if e is InputEventMouseMotion:
		direction=clampf(direction+e.relative.x*.015,-1.,1.)
		if e.relative.length()>12.:twitch=true
		return false
	if e.is_action(keys.FAST):fast=e.is_pressed();return false
	if e.is_action(keys.LIFT):
		lifting=e.is_pressed();suppress_zoom=lifting
		if lifting and phase=="bite":strike(s)
		elif lifting and phase=="nibble":lost(s,"Too soon · bait taken.")
		return true
	if e.is_action(keys.PULL):
		pulling=e.is_pressed()
		if phase=="":
			if pulling:charging=0.
			elif charging>=0.:cast();charging=-1.
		elif phase=="landed" and pulling:collect(s)
		return true
	for action in [keys.FASTER,keys.SLOWER,keys.PLUS,keys.MINUS,keys.DEEP,keys.SHALLOW]:
		if not e.is_action_pressed(action):continue
		var signum:=1 if action in [keys.FASTER,keys.PLUS,keys.DEEP] else -1
		if action in [keys.FASTER,keys.SLOWER]:s.speed=clampi(s.speed+signum,1,4)
		elif action in [keys.PLUS,keys.MINUS]:s.drag=clampf(s.drag+signum*.05,.08,.98)
		else:s.depth=clampf(s.depth+signum*.5,.5,30.)
		return true
	return false

func water(at:Vector2) -> bool:
	var ground:float=game.atlas.height_at(at)
	if ground>-.28:return false
	var port_id:int=game.atlas.nearest(at)
	var h=game.ocean.harbors.get(port_id)
	if h and at.distance_squared_to(game.atlas.ports[port_id].p)<180000.:
		var local:Vector2=game.atlas.local_at(port_id,at)
		if h.on_pier(local) or h.on_apron(local) or is_finite(h.walkway_height(local)) or h.room_at(local)!="":return false
		if h.bounds.has_point(local) and h.ground(local)>.04:return false
	var ship:Vector3=game.vessel.to_local(Vector3(at.x,game.vessel.global_position.y,at.y)-game.chart_origin)
	if absf(ship.z)<game.stow.length*.49 and absf(ship.x)<game.stow.half_width(ship.z)+.08:return false
	return true

func cast_point() -> Vector2:
	var eye:Vector3=game.eye.global_position+game.chart_origin
	var ray:Vector3=-game.eye.global_basis.z
	var from:=Vector2(eye.x,eye.z)
	var direction:=Vector2(ray.x,ray.z).normalized()
	if direction.is_zero_approx() or ray.y>.66:return Vector2.INF
	var distance:float=sim.far_cast
	if ray.y<-.08:
		# Refine the aim against the game's live wave at the potential impact point.
		for i in 3:
			var p:=from+direction*distance
			var surface:float=game.ocean.wave(p,game.clock,game.storm)
			distance=clampf((eye.y-surface)*Vector2(ray.x,ray.z).length()/-ray.y,sim.near_cast,sim.far_cast)
	for offset:float in [0.,.13,-.13,.28,-.28]:
		for d:float in [distance,minf(sim.far_cast,distance+2.),maxf(sim.near_cast,distance-2.)]:
			var at:=from+direction.rotated(offset)*d
			if water(at):return at
	return Vector2.INF

func cast():
	if not equipped or busy():return
	var s:=hand()
	var why:=blocker()
	if why=="":why=Gear.problem(s,game.econ)
	if why!="":game.ui.message(why);return
	sim.far_cast=lerpf(7.,Gear.CAST[Gear.rank(s.rod)-1],clampf(charging/1.4 if charging>=0. else .6,0.,1.))
	var at:=cast_point()
	if not at.is_finite():game.ui.message("Face open water within casting distance.");return
	var e=game.econ
	var area:Vector2=game.geographic(at)
	var base:Vector2=Vector2(game.eye.global_position.x,game.eye.global_position.z)+Vector2(game.chart_origin.x,game.chart_origin.z)
	s.cast.merge({"origin_zone":Method.Waters.region(area.x,area.y),"phase":"cast","age":0.,"wait":24.,"float_at":at,"anchor_at":at,"base":base,"world_ship":game.p,
		"length":base.distance_to(at),"ashore":game.ashore,"port":game.last_port,"tension":0.,"progress":0.,"move_clock":0.,
		"random_state":e.dice.randi(),"bottom":-game.atlas.height_at(at),"depth":.04})
	e.career.add("casts")
	if not Gear.fitted("bait",s.bait):
		Gear.adjust(e,s.bait,-1);e.career.add("bait")
	tackle.sound("cast",game.eye.global_position,game.muted)
	game.write_save()

func strike(s:Dictionary):
	var r:Dictionary=s.cast
	if r.get("phase","")!="bite":return
	r.tracked_hook=true
	game.econ.career.add("hooked")
	var progress:float=r.progress
	sim.begin(r);r.progress=progress*.45;pulling=false
	game.ui.message("Fish on! Reel and ease the drag.")
	game.write_save()

func lost(s:Dictionary,msg:String,snap:=false):
	if s.cast.get("phase","")=="fight":game.econ.career.add("lost")
	if snap:
		s.hook="";s.leader=""
		if Gear.fitted("bait",s.bait):s.bait=""
	s.cast.clear()
	if s.holder<0:reset_input()
	game.ui.message(msg);game.write_save()

func collect(s:Dictionary):
	var name_text:String=s.cast.species
	var grams:int=s.cast.grams
	if game.econ.land_fish(s.cast,not game.ashore):
		game.ui.message("Landed %s · %s"%[name_text,Weight.grams(grams)])
		catch_icon.texture=Gear.icon(Gear.D.data.species[name_text].id)
		catch_icon.show();catch_icon.set_meta("until",game.clock+3.)
	else:
		s.cast.phase="landed";game.ui.message("Inventory full · catch secure. Free a slot and click to collect.")
	game.write_save()

func step(dt:float):
	if bag.is_empty():return
	if catch_icon.visible and game.clock>catch_icon.get_meta("until",0.):catch_icon.hide()
	if charging>=0.:charging=minf(1.4,charging+dt)
	if mode and (game.clock>=next_check or next_check>game.clock+.2):
		current_target=Rail.nearby(game,bag);next_check=game.clock+.09
	for i in bag.rods.size():
		var s:Dictionary=bag.rods[i]
		if s.cast.is_empty():continue
		if s.holder>=0 and bag.mounts[s.holder].hull!=game.econ.hull:continue
		advance(s,dt,bag.selected==i)
	twitch=false;direction=move_toward(direction,0.,dt*2.)

func advance(s:Dictionary,dt:float,held:bool):
	var r:Dictionary=s.cast
	if r.phase=="landed":return
	var reel:=held and pulling
	var lift:=held and lifting
	var loc:Vector3=game.eye.global_position
	if s.holder>=0:loc=game.vessel.to_global(bag.mounts[s.holder].at)
	loc+=game.chart_origin
	var base:=Vector2(loc.x,loc.z)
	var at:Vector2=r.float_at
	if not r.has("length"):r.length=base.distance_to(at);r.bottom=-game.atlas.height_at(at);r.depth=.2
	var range_m:float=r.length*(1.-.92*r.progress*.01)
	if base.distance_to(at)>range_m:at=base+(at-base).limit_length(range_m)
	r.move_clock=r.get("move_clock",0.)+dt
	if r.move_clock>=.25:
		r.move_clock=0.
		if not water(at) and r.phase not in ["landing","fight"]:
			if not water(r.float_at):lost(s,"Line brought in at the water’s edge.");return
			at=r.float_at
		r.bottom=-game.atlas.height_at(at)
	r.float_at=at
	var p:Vector3=Vector3(at.x,game.ocean.wave(at,game.clock,game.storm),at.y)-game.chart_origin
	if r.phase!="fight":r.age+=dt
	match r.phase:
		"cast":
			if r.age>=sim.flight:
				r.phase="waiting";r.age=0.;r.wait=1. if s.method==2 else 24.;tackle.splash(p,game.clock,.4);tackle.sound("plip",p,game.muted)
		"waiting":
			Method.present(s,r.bottom,dt,reel,lift,held and twitch,0. if r.ashore else game.speed*1.94384)
			if reel:
				r.progress+=dt*(2.1 if s.method==2 else 6.)*s.speed*(2. if fast else 1.)*18./maxf(r.length,6.)
				if r.progress>=100.:r.clear();reset_input();return
			r.wait-=dt
			if r.wait<=0.:
				r.wait=1. if s.method==2 else 24.
				if r.has("species") or Method.roll(game,s,r.wait):
					r.phase="nibble";r.age=0.;tackle.sound("plip",p,game.muted)
		"nibble":
			if r.age>=1.25:r.phase="bite";r.age=0.;tackle.splash(p,game.clock,.73);tackle.sound("splash",p,game.muted)
		"bite":
			if r.age>=clampf(7.5-r.power,3.5,7.):lost(s,"Missed strike · the fish got away.")
		"fight":
			var result:String=sim.advance(r,dt,reel,game.storm,s,lift,held and fast,direction if held else 0.)
			if result=="land":r.phase="landing";r.age=0.;pulling=false;tackle.sound("land",p,game.muted)
			elif result=="break":lost(s,"Line snapped · replace hook, leader and any lure.",true)
			elif result=="escape":lost(s,"The hook came free in the slack.")
		"landing":
			if r.age>2. and held:collect(s)

const View=preload("res://fishing/display.gd")
func draw(t:float):
	if bag.is_empty():return
	tackle.draw(game,t)
	for i in bag.mounts.size():
		var m:Dictionary=bag.mounts[i]
		if m.hull!=game.econ.hull:
			if mounts.has(i):mounts[i].hide()
			continue
		if not mounts.has(i):
			var node:=View.object("RailHolder",1);add_child(node);mounts[i]=node
			load("res://MarineGear/RailGauge.gd").set_span(node,m.width)
		mounts[i].visible=game.active
		mounts[i].global_transform=game.vessel.global_transform*Transform3D(Basis(Vector3.UP,m.angle),m.at)
	for i in bag.rods.size():
		var s:Dictionary=bag.rods[i]
		var held:bool=bag.selected==i
		var socket=null
		if s.holder>=0 and mounts.has(s.holder) and mounts[s.holder].visible:
			socket=mounts[s.holder].find_child("RodSeat",true,false)
		if not game.active or (not held and socket==null):
			if views.has(i):views[i].hide()
			continue
		if not views.has(i):views[i]=View.new();add_child(views[i])
		views[i].paint(game,s,socket,t,held)
	var r:Dictionary=game.econ.rod
	var phase:String=r.get("phase","")
	panel.visible=equipped and game.page=="" and (phase!="" or charging>=0.)
	game.ui.catch_card.visible=panel.visible and phase in ["fight","bite","landed"]
	if panel.visible:
		var s:=hand()
		var n:float=r.get("tension",0.)
		strain_bar.value=n if charging<0. else charging*100./1.4
		distance_bar.value=r.get("progress",0.)
		strain_label.text="Cast power   %d%%"%strain_bar.value if charging>=0. else "Line tension   %d%%   ·   Drag %d%%"%[n,s.drag*100]
		distance_label.text="Retrieval   %d%%   ·   Speed %d"%[distance_bar.value,s.speed]
		strain_style.bg_color=Color("#ef3826") if n>sim.high else Color("#57d41a")
		game.ui.catch_help.text=keys.label(keys.LIFT)+" to strike!" if phase=="bite" else "Collect with "+keys.label(keys.PULL) if phase=="landed" else "Reel in bursts. Ease off on red."

func hint()->String:
	if not mode:return "[%s] Fishing mode"%keys.label(keys.MODE)
	if not current_target.is_empty():
		var use:="Fit holder"
		if current_target.has("index"):use="Take rod" if Rail.occupant(bag,current_target.index)>=0 else "Mount rod" if equipped else "Remove holder"
		return "[%s] %s"%[keys.label(keys.MOUNT),use]
	if not equipped:return "1–5 Rods   ·   [%s] Normal"%keys.label(keys.MODE)
	var s:=hand()
	var r:Dictionary=s.cast
	var mode_text:String=Gear.TYPES[s.method]
	if s.method==0:mode_text+="  %.1f m"%s.depth
	if r.is_empty():return "%s  ·  %s cast  ·  Drag %d%%  ·  Speed %d"%[mode_text,keys.label(keys.PULL),s.drag*100,s.speed]
	return mode_text+"  ·  "+str({"cast":"Casting","waiting":r.get("style","") if s.method==2 else "Line out","nibble":"Nibble · wait","bite":keys.label(keys.LIFT)+" strike!","fight":"Reel and ease","landing":"Landing","landed":"Click to collect"}.get(r.phase,""))
