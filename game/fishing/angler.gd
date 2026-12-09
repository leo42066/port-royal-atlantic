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
	if not game.econ.gear.pole:return "Buy a fishing pole at Provisions."
	if game.econ.carry_id!="":return "Set down the package before fishing."
	if game.ashore:
		var port=game.ocean.harbors.get(game.last_port)
		if not port or port.room_at(game.foot)!="":return "Take the pole outside to the water."
	elif game.below or game.in_aft_cabin():return "Step onto the open deck to fish."
	elif game.station!="":return "Secure the sail line before fishing."
	return ""

func saved_equipment():
	pulling=false;panel.hide();tackle.clear_water()
	equipped=game.econ.gear.get("pole_out",false) and game.econ.gear.pole
	tackle.visible=equipped and game.active

func put_away(persist:=true):
	var rod:Dictionary=game.econ.rod
	if rod.get("phase","")=="fight":game.econ.career.add("lost")
	if rod.get("phase","") in ["cast","waiting"]:
		game.econ.gear.bait+=1
		game.econ.inventory_slots.overflow(game.econ)
	if rod.get("phase","") in ["landing","landed"]:rod.phase="landed"
	else:rod.clear()
	equipped=false;pulling=false;game.econ.gear["pole_out"]=false
	tackle.clear_water();tackle.hide();panel.hide()
	if persist:game.write_save()

func toggle():
	if equipped:
		put_away();game.ui.message("Fishing pole put away.");return
	var reason:=blocker()
	if reason!="":game.ui.message(reason);return
	game.frost.put_away()
	game.mount_lamps.cancel()
	game.sea_work.hook.reset()
	equipped=true;game.econ.gear["pole_out"]=true;game.write_save()
	game.ui.message("%s to cast toward open water. The hook baits automatically."%keys.label(keys.PULL))

func input(e:InputEvent) -> bool:
	if e is InputEventKey and e.echo:return false
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and not e.pressed:suppress_zoom=false
	if game.page=="fish_keys" and keys.capture(e):return true
	if not game.active or game.page!="":
		pulling=false
		return false
	if e.is_action_pressed(keys.EQUIP):
		toggle();return true
	if not equipped:return false
	if e.is_action_pressed(keys.CANCEL):
		suppress_zoom=e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT
		put_away();game.ui.message("Line brought in. Pole put away.");return true
	if e.is_action_pressed(keys.PULL):
		var rod:Dictionary=game.econ.rod
		match rod.get("phase",""):
			"":cast()
			"fight":pulling=true
			"landed":
				var species:String=rod.species
				if game.econ.land_fish(rod,not game.ashore):
					game.write_save()
					game.ui.message("Collected "+species+". Press "+keys.label(keys.PULL)+" to cast again.")
				else:game.ui.message("Inventory full. Make room to collect "+species+" from the line.")
			"cast","waiting":game.ui.message("Your line is out. Wait for a bite, or use "+keys.label(keys.CANCEL)+" to bring it in.")
			"landing":game.ui.message("Bringing the catch aboard.")
		return true
	if e.is_action_released(keys.PULL):pulling=false;return true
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
	var why:=blocker()
	if why!="":game.ui.message(why);return
	if game.econ.gear.bait<=0:game.ui.message("Out of bait. Provisions sells it in port.");return
	var at:=cast_point()
	if not at.is_finite():game.ui.message("Face open water within casting distance.");return
	var book=game.econ
	var port:int=game.atlas.nearest(at)
	var depth:float=-game.atlas.height_at(at)
	var offshore:bool=at.distance_to(game.atlas.ports[port].p)>950. and depth>12.
	var area:Vector2=game.geographic(at)
	var lat:=area.x
	var lon:=area.y
	var fisheries=preload("res://career/fisheries.gd")
	var zone:String=fisheries.region(lat,lon)
	var date:=Time.get_date_dict_from_unix_time(floori((game.weather.world.utc(game.clock)-2440587.5)*86400.))
	var table:Dictionary=fisheries.coastal_population(lat,lon,depth,offshore,date.month)
	var catch_data:=Catalog.sample_table(book.dice,table)
	catch_data.merge({"origin_zone":zone,"catch_lat":lat,"catch_lon":lon,"origin_port":port})
	var base:=Vector2(game.eye.global_position.x+game.chart_origin.x,game.eye.global_position.z+game.chart_origin.z)
	var close_at:=at
	for i in range(1,10):
		var spot:=at.lerp(base,i*.1)
		if not water(spot):break
		close_at=spot
	var rng:=RandomNumberGenerator.new();rng.seed=book.dice.randi()
	book.rod=catch_data
	book.rod.merge({"phase":"cast","age":0.,"wait":book.dice.randf_range(sim.min_wait,sim.max_wait)*(1.+.12*game.storm+.09*(catch_data.power-1.)),
		"random_state":rng.state,"float_at":at,"anchor_at":at,"close_at":close_at,"base":base,
		"ashore":bool(game.ashore),"port":int(game.last_port),"world_ship":game.p,"tension":0.,"progress":0.,"splash_next":3.,"creak_at":0.,"move_clock":0.})
	book.career.add("casts")
	book.gear.bait-=1;pulling=false
	tackle.sound("cast",game.eye.global_position,game.muted)
	game.write_save()

func world_float(r:Dictionary) -> Vector3:
	var p:Vector2=r.float_at
	return Vector3(p.x,game.ocean.wave(p,game.clock,game.storm)+.04,p.y)

func touch_water(r:Dictionary,cue:String,amount:float):
	var p:Vector3=world_float(r)-game.chart_origin;tackle.splash(p,game.clock,amount);tackle.sound(cue,p,game.muted)

func move_float(r:Dictionary,dt:float):
	# The cast point initially stays in the water. A moving boat begins towing
	# the float only as it takes the slack out of the line.
	var position:Vector2=r.float_at
	var anchor:Vector2=r.anchor_at
	var close:Vector2=r.close_at
	var viewer:=Vector2(game.eye.global_position.x+game.chart_origin.x,game.eye.global_position.z+game.chart_origin.z)
	if not r.ashore:
		var shift:Vector2=game.p-r.world_ship
		var delta:=viewer-anchor
		if delta.length()>sim.far_cast:
			anchor+=delta.normalized()*(delta.length()-sim.far_cast)
		close+=shift
		r.world_ship=game.p
	r.move_clock+=dt
	var prog:float=r.progress*.01
	var target:=anchor.lerp(close,prog*.94)
	var tangent:Vector2=(anchor-viewer).normalized().orthogonal()
	if r.phase=="fight":target+=tangent*sin(r.age*1.35)*(.75-.48*prog)
	# Validate a short path periodically rather than resampling the chart every frame.
	if r.move_clock>=.12:
		r.move_clock=fmod(r.move_clock,.12)
		if water(target):r["wet_target"]=target
		elif not water(position):
			var found:=cast_point()
			if found.is_finite():r["wet_target"]=found;anchor=found;close=found
			else:r["stranded"]=true;return
	r.float_at=position.lerp(r.get("wet_target",position),1.-exp(-dt*7.))
	r.anchor_at=anchor;r.close_at=close

func step(dt:float):
	if not equipped:return
	var r:Dictionary=game.econ.rod
	var why:=blocker()
	if why!="" or (not r.is_empty() and r.get("phase","")!="landed" and (r.ashore!=game.ashore or (r.ashore and (r.port!=game.last_port or r.base.distance_to(game.atlas.at(game.last_port,game.foot))>15.)))):
		put_away()
		game.ui.message(why if why!="" else "You moved away from the cast. Bring the pole out again at the water.")
		return
	if r.is_empty() or r.get("phase","")=="landed":return
	if r.phase!="landing":move_float(r,dt)
	if r.get("stranded",false):put_away();game.ui.message("Line recovered at the water’s edge.");return
	match r.phase:
		"cast":
			r.age+=dt
			if r.age>=sim.flight:r.phase="waiting";r.age=0.;touch_water(r,"plip",.3)
		"waiting":
			r.age+=dt;r.wait-=dt
			if r.wait<=0.:
				game.econ.career.add("hooked");game.econ.career.add("bait");r.tracked_hook=true
				sim.begin(r);pulling=false;touch_water(r,"splash",.6)
				game.ui.message("Fish on! Hold %s to pull. Release to ease."%keys.label(keys.PULL))
				game.write_save()
		"fight":
			var result:String=sim.advance(r,dt,pulling,game.storm)
			if result=="land":
				r.phase="landing";r.age=0.;pulling=false
				touch_water(r,"splash",.86);game.write_save()
			elif result!="":
				game.econ.career.add("lost")
				game.econ.rod.clear();pulling=false;tackle.clear_water();panel.hide()
				game.ui.message("The line broke." if result=="break" else "The hook came free in the slack.")
				game.write_save()
			else:
				if r.age>=r.splash_next and r.force>1.:
					touch_water(r,"splash",.55+r.power*.18);r.splash_next=r.age+3.8+r.power
				if r.tension>sim.high and r.age>=r.creak_at:
					tackle.sound("creak" if r.tension<sim.critical else "strain",game.eye.global_position,game.muted)
					r.creak_at=r.age+2.9
		"landing":
			r.age+=dt
			if r.age>=sim.landing:
				var species:String=r.species;var grams:int=r.grams
				var kept:bool=game.econ.land_fish(r,not game.ashore)
				tackle.clear_water();tackle.sound("land",game.eye.global_position,game.muted)
				if not kept:r.phase="landed"
				game.ui.message(("Landed %s · %s · added to inventory."%[species,Weight.grams(grams)]) if kept else "Inventory full. Your catch is held on the line. Open inventory to collect it after making room.")
				game.write_save()

func draw(t:float):
	tackle.visible=equipped and game.active and not game.below
	var r:Dictionary=game.econ.rod
	panel.visible=tackle.visible and game.page=="" and r.get("phase","")=="fight"
	game.ui.catch_card.visible=panel.visible
	if panel.visible:game.ui.catch_help.text="Hold %s to pull. Release to ease."%keys.label(keys.PULL)
	if not tackle.visible:return
	tackle.draw(game,r,t,sim.flight,sim.landing)
	if panel.visible:
		var n:float=r.tension
		strain_bar.value=n;distance_bar.value=r.progress
		strain_label.text="Line tension   %d%%   ·   %s"%[floori(n),sim.band(n)]
		distance_label.text="Retrieval   %d%%"%floori(r.progress)
		strain_style.bg_color=Color("#57d41a") if n>=sim.low and n<sim.high else Color("#ef3826") if n>=sim.critical else Color("#f3ad28")

func hint() -> String:
	if game.econ.rod.get("phase","")=="landed":return keys.label(keys.PULL)+" or [I] to collect the catch" if equipped else "[I] Collect the catch from your line"
	if not equipped:return "[%s] Fishing pole"%keys.label(keys.EQUIP)
	var cancel:String=keys.label(keys.CANCEL)
	match game.econ.rod.get("phase",""):
		"waiting":return "Line out   ·   %s cancel"%cancel
		"fight":return "Hold %s to pull   ·   Release to ease"%keys.label(keys.PULL)
		"landing":return "Landing fish"
		"cast":return "Casting"
	return "%s cast   ·   %s put away"%[keys.label(keys.PULL),cancel]
