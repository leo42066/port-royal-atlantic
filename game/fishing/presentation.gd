extends RefCounted
const Gear=preload("res://fishing/gear.gd")
const Waters=preload("res://career/fisheries.gd")
const Catalog=preload("res://fishing/catalog.gd")

static func chances(lat:float,lon:float,depth:float,offshore:bool,month:int,s:Dictionary,kn:float)->Dictionary:
	var school:=Waters.coastal_population(lat,lon,depth,offshore,month)
	var total:=0.
	for name in school:
		var row:Dictionary=Catalog.Expansion.data.species.get(name,{})
		if not row.get("peak",[]).is_empty() and not float(month) in row.peak:school[name]/=.35
		total+=school[name]
	var result:={}
	var idx:int=Gear.D.data.baits.find(s.bait)
	if idx<0 or total<=0.:return result
	var r:Dictionary=s.cast
	var d:float=r.get("depth",s.depth)
	for name in school:
		var f:Dictionary=Gear.D.data.species[name]
		var mult:float=[0.,.45,1.][int(f.preferences[idx])]
		var diff:=absi(int(f.hook)-Gear.rank(s.hook))
		if diff>1 or mult==0. or school[name]<=0.:continue
		if diff==1:mult*=.5
		if not float(month) in f.peak:mult*=float(f.off)
		if name=="Atlantic cod" and lat>=65. and lon>0. and month not in [1,2,3,4]:mult*=.6
		var layer:String=f.layer
		match layer:
			"bed":mult*=clampf(1.-(depth-d)/maxf(3.,depth*.8),.08,1.)
			"deep":mult*=clampf(d/maxf(1.,depth*.5),.12,1.)
			"surface":mult*=clampf(1.-d/6.,.05,1.)
			"ocean":mult*=clampf(1.-d/28.,.05,1.)
		match int(s.method):
			0:mult*=clampf(1.-maxf(0.,kn-.65)*.48,0.,1.)
			1:
				var reach:float=[0,6,14,45,130,360][Gear.rank(s.sinker)]
				if depth>reach or d<depth-.6:continue
				mult*=clampf(1.3-kn*1.25,0.,1.)
			2:
				var style:String=r.get("style","Still")
				if style=="Still":continue
				var ideal:=1. if layer in ["bed","deep"] else 3. if layer=="ocean" else 2.
				mult*=clampf(1.-absf(ideal-s.speed)*.19,.35,1.)
				if style=="Lift and drop" and layer not in ["bed","deep"]:mult*=.54
				if style=="Twitch" and layer=="bed":mult*=.5
				if style=="Straight" and s.bait in ["HeavyJig","WoodenMinnow"]:mult*=.73
				if style=="Stop and go" and layer=="ocean":mult*=.7
			3:
				var optimum:float=5.6 if layer=="ocean" else 2.3 if layer=="shoal" else 1.4
				mult*=clampf(1.-absf(kn-optimum)/optimum,0.,1.)
				if s.bait=="TrollingFeather" and kn<3.:mult*=.2
		if mult>0.:result[name]=float(school[name])/total*f.chance*mult
	return result

static func present(s:Dictionary,bottom:float,dt:float,reel:bool,lift:bool,twitch:bool,kn:float):
	var r:Dictionary=s.cast
	var depth:float=r.get("depth",.01)
	var style:String="Still"
	match int(s.method):
		0:depth=move_toward(depth,s.depth,dt*1.3)
		1:depth+=dt*(.25+Gear.rank(s.sinker)*.46)
		2:
			if twitch:r.twitch=1.
			r.twitch=maxf(0.,r.get("twitch",0.)-dt)
			if lift:r.lift=2.
			r.lift=maxf(0.,r.get("lift",0.)-dt)
			if reel and not r.get("moving",false) and r.get("paused",0.)>.3:r.stopgo=2.4
			r.moving=reel
			r.paused=0. if reel else r.get("paused",0.)+dt
			r.stopgo=maxf(0.,r.get("stopgo",0.)-dt)
			if r.twitch>0.:style="Twitch"
			elif r.lift>0.:style="Lift and drop"
			elif r.stopgo>0.:style="Stop and go"
			elif reel:style="Straight"
			depth+=dt*((1.25 if s.bait=="HeavyJig" else .36)-(.29*s.speed if reel else 0.)-(2. if lift else .0))
		3:depth=move_toward(depth,maxf(.12,3.4-kn*.48),dt*.7)
	r.depth=clampf(depth,.04,maxf(.04,bottom-.1))
	r.style=style

static func roll(g,s:Dictionary,elapsed:=24.)->bool:
	var e=g.econ
	var r:Dictionary=s.cast
	var at:Vector2=r.float_at
	var port:int=g.atlas.nearest(at)
	var depth:float=-g.atlas.height_at(at)
	var area:Vector2=g.geographic(at)
	var date:=Time.get_date_dict_from_unix_time(floori((g.weather.world.utc(g.clock)-2440587.5)*86400.))
	var weights:=chances(area.x,area.y,depth,at.distance_to(g.atlas.ports[port].p)>950. and depth>12.,date.month,s,0. if r.ashore else absf(g.speed)*1.94384)
	if not draw(e.dice,r,weights,elapsed):return false
	r.merge({"origin_zone":Waters.region(area.x,area.y),"catch_lat":area.x,"catch_lon":area.y,"origin_port":port},true)
	return true

static func draw(dice:RandomNumberGenerator,r:Dictionary,weights:Dictionary,elapsed:float)->bool:
	var total:=0.
	for n in weights.values():total+=n
	if total<=0. or dice.randf()>=1.-pow(1.-minf(.999,total*.01),elapsed/24.):return false
	r.merge(Catalog.sample_table(dice,weights),true)
	return true
