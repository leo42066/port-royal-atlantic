extends Node3D
const SPOTTING_DISTANCE=560.
const CANDLE_SECONDS=8.*3600.
var game
var cask:Node3D
var hook=preload("res://rope_hook.gd").new()
func setup(voyage):
	game=voyage;add_child(hook);hook.setup(self)

func at_target(world: Vector3,reach: float,angle: float) -> bool:
	var offset:Vector3=world-game.eye.global_position
	return offset.length()<=reach and (-game.eye.global_basis.z).dot(offset.normalized())>angle

func free_deck() -> bool:
	return game.active and game.page=="" and not game.ashore and not game.helm and not game.below and game.station==""

func at_lantern() -> bool:
	if not free_deck(): return false
	for lamp in game.ship_lamps.lights:
		if at_target(lamp.global_position,2.8,.965): return true
	return false

func at_barrel() -> bool:
	return free_deck() and is_instance_valid(cask) and at_target(cask.global_position,3.8,.935)

func prompt() -> String:
	var gear:Dictionary=game.econ.gear
	if at_lantern():
		if gear.wax<=0: return "Candle spent · [R] Replace" if gear.candles>0 else "Candle spent · No spare candles"
		return "Candle %d%% · [L] %s" % [ceili(gear.wax),"Snuff" if gear.lit else "Light"]
	if at_barrel(): return "[G] Recover drifting barrel" if absf(game.speed)<1. else "Slow alongside to recover the barrel"
	return ""

func candle_input(code: Key) -> bool:
	if code not in [KEY_L, KEY_R] or not at_lantern(): return false
	var gear:Dictionary=game.econ.gear
	if code==KEY_L and gear.wax>0:
		gear.lit=not gear.lit
	elif code==KEY_R and gear.wax<=0 and gear.candles>0:
		gear.candles-=1
		gear.wax=100.
		gear.lit=false
	game.write_save()
	return true

func spawn_drift():
	var book=game.econ
	var forward:=Vector2(sin(game.heading),-cos(game.heading))
	var rng:RandomNumberGenerator=book.flotsam
	for attempt in 6:
		var xy:Vector2=game.p+forward*rng.randf_range(65,145)+forward.orthogonal()*rng.randf_range(-23,23)
		if game.atlas.height_at(xy)>-1.25:continue
		book.drift=book.Salvage.reward(rng)
		book.drift.merge({"at":xy,"age":0.,"subpixel":Vector2.ZERO})
		return

func recover(hooked:=false) -> String:
	var book=game.econ
	if game.econ.drift.is_empty():return "No barrel alongside."
	if not hooked and absf(game.speed)>=1.: return "Slow to less than 2 kn and bring the barrel alongside."
	if not book.carry_id.is_empty(): return "Set down the package in your hands first."
	book.take_drift_cask()
	game.stow.sync()
	clear_cask()
	return "Recovered a sealed cask · F open or G set down."

func clear_cask():
	if is_instance_valid(cask): cask.free()
	cask=null

func step(dt: float):
	var book=game.econ
	for lamp in book.gear.lamps:
		if lamp.lit and lamp.hull==book.hull:
			lamp.wax=maxf(0.,lamp.wax-100.*dt/CANDLE_SECONDS)
			if lamp.wax<=0.:lamp.lit=false
	if book.gear.lit:
		book.gear.wax=maxf(0.,float(book.gear.wax)-100.*dt/CANDLE_SECONDS)
		if book.gear.wax<=0.: book.gear.lit=false
	var port_distance:float=game.p.distance_to(game.atlas.ports[game.closest].p)
	if not book.drift.is_empty():
		if game.tied or game.ashore or game.p.distance_to(book.drift.at)>SPOTTING_DISTANCE:
			book.drift.clear()
			clear_cask()
		else:
			book.drift.age+=dt
			if hook.mode!="caught":
				var move:Vector2=Vector2(-sin(game.from),cos(game.from))*.09*dt+book.drift.get("subpixel",Vector2.ZERO)
				var next:Vector2=book.drift.at+move
				book.drift.subpixel=move-(next-book.drift.at)
				if game.atlas.height_at(next)<-.4:book.drift.at=next
	if not game.ashore and not game.tied and not game.anchored and absf(game.speed)>.15 and port_distance>150. and not game.panama.active():
		book.sea_time+=dt
		if book.sea_time>=book.next_drift and book.drift.is_empty():
			spawn_drift()
			book.next_drift=book.sea_time+(book.Salvage.interval(book.flotsam) if not book.drift.is_empty() else 47.)

	hook.step(dt)

func draw(t: float):
	hook.draw()
	var book=game.econ
	if book.drift.is_empty():
		clear_cask()
	else:
		if not is_instance_valid(cask):
			cask=game.stow.geometry({"kind":"Barrel","lb":65})
			add_child(cask)
		var at:Vector2=book.drift.at
		cask.position=Vector3(at.x,game.ocean.wave(at,t,game.storm)+.14-minf(1.,maxf(0.,3.-book.drift.age)),at.y)
		var h:float=game.ocean.wave(at,t,game.storm)
		var slope:=Vector3(h-game.ocean.wave(at+Vector2.RIGHT,t,game.storm),1.,h-game.ocean.wave(at+Vector2.DOWN,t,game.storm)).normalized()
		cask.basis=Basis(Quaternion(Vector3.UP,slope))*Basis.from_euler(Vector3(.14,.59,1.14))
