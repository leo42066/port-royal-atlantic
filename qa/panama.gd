extends SceneTree
var fails=0
func check(ok:bool,what:String):
	if not ok:print("FAIL ",what);fails+=1
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	g.new_game(18,0,2)
	var c=g.panama
	for direction in [1,-1]:
		for j in 3:
			var f=j if direction>0 else 2-j
			c.reset()
			g.p=Vector2(c.CX,c.entrance(f,direction)-60*direction)
			g.heading=PI if direction>0 else 0.
			g.tied=false;g.ashore=false;g.below=false;g.helm=true;g.sail=.86
			g._process(.02)
			check(c.take(),"entry")
			check(not g.helm and g.sail==0,"free deck")
			check(not c.request(92,f,direction,g.p,g.heading),"lane exclusive")
			check(c.available(f,-direction),"opposite lane available")
			var rises=[];var times={};var saved=false
			for t in 1600:
				if c.trips[-1].phase=="hold":break
				g._physics_process(1.)
				var v=c.trips[-1]
				if v.phase=="lift":
					times[v.n]=times.get(v.n,0)+1
					check(absf(c.surface(g.p)-v.h)<.001,"hull and water agree")
					for gate in (c.COUNTS[f]+1):check(c.opening(f,direction,gate)==0.,"open gate on lift")
					if not saved and v.elapsed>21.:
						g.deck.y-=.5
						var old=c.snapshot()
						var state:Vector2=g.p
						check(g.write_save(),"save");c.reset()
						check(g.read_save(),"reload")
						check(c.active() and absf(c.trips[-1].elapsed-old.trips[-1].elapsed)<.001 and state.distance_to(g.p)<.1 and not g.helm,"mid lift restore");saved=true
				if t%60==0:g._process(.02)
			check(times.size()==c.COUNTS[f],"chamber count")
			for n in times:check(times[n]==(211 if c.uphill(f,direction) else 60),"duration "+str(times))
			var end:Vector2=g.p;g._physics_process(20.)
			check(c.trips[-1].phase=="hold" and g.p==end and not c.take(),"wait at exit")
			g.deck=g.helm_position();g.toggle_walk();check(c.take() and not c.active(),"release")
			print("CANAL ",direction," ",c.NAMES[f]," ",times," saved ",saved," released ",g.p)
	print("CANAL FAILURES ",fails)
	quit(fails)
