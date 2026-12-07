extends SceneTree
const Locks=preload("res://world/inland_locks.gd")
const Fleet=preload("res://fleet.gd")
var failures:=0
var passes:=0
func check(ok:bool,detail:String):
	if not ok:
		failures+=1
		print("LOCK FAIL ",detail)
func _initialize():call_deferred("run")
func run():
	var game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.set_process(false);game.set_physics_process(false)
	game.new_game(0,0,5)
	game.tied=false;game.ashore=false;game.helm=true
	var locks=game.inland
	for site in locks.sites.values():
		for lane in int(site.lanes):
			for direction:int in [1,-1]:
				locks.reset()
				var axis:Vector2=site.axis
				var lateral:Vector2=site.cross*locks.axis_x(site,lane)
				var centre:Vector2=site.center+lateral
				game.heading=atan2(direction*axis.x,-direction*axis.y)
				game.speed=0.
				var first:int=0 if direction==1 else site.steps
				game.p=centre+axis*(locks.edge(site,first)-direction*24.)
				locks.stream(game.p)
				check(game.atlas.height_at(game.p)<-.64,site.name+" approach aground")
				check(locks.contact(centre+axis*locks.edge(site,first),game.heading),site.name+" entry was open")
				if not locks.take() or locks.progress.is_empty() or locks.progress.site!=site.id:
					check(false,site.name+" wrong approach "+str(locks.progress));continue
				for turn in int(site.steps):
					var cell:int=turn if direction==1 else int(site.steps)-1-turn
					var mid:Vector2=centre+axis*(locks.edge(site,cell)+Locks.LENGTH*.5)
					for n in 23:
						var step_to:Vector2=game.p.move_toward(mid,2.5)
						if game.p==mid:break
						game.advance_boat(step_to)
						if game.p!=step_to:
							check(false,site.name+" approach obstruction at "+str(step_to)+" bed "+str(game.atlas.height_at(step_to)));break
					check(game.p.distance_to(mid)<1.,site.name+" chamber centre")
					if not locks.take() or not locks.cycling():check(false,site.name+" cycle did not start");break
					locks.advance(5.)
					if site.id=="soo" and direction==1 and lane==0:
						var snapshot:Dictionary=locks.snapshot()
						check(game.write_save("manual") and game.read_save(),site.name+" save or load failed")
						check(snapshot==locks.snapshot(),site.name+" partial cycle lost")
						locks.stream(game.p)
					var initial:float=locks.raised_surface(game.p)
					locks.advance(100.)
					check((locks.raised_surface(game.p)-initial)*direction>0.,site.name+" water level")
					var exit_gate:int=cell+1 if direction==1 else cell
					var target:Vector2=centre+axis*(locks.edge(site,exit_gate)+direction*(Fleet.LENGTH[5]*.5+1.))
					for n in 30:
						if game.p==target:break
						var step_to:Vector2=game.p.move_toward(target,2.)
						game.advance_boat(step_to)
						if game.p!=step_to:check(false,site.name+" exit obstructed at "+str(step_to));break
						locks.advance(.01)
				check(locks.progress.is_empty(),site.name+" lock did not release")
				passes+=1
	print("LOCKAGES sites=%d transits=%d failures=%d"%[locks.sites.size(),passes,failures])
	game.free();await process_frame;quit(int(failures>0))
