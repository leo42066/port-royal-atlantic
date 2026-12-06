class_name ForgeVoyageStorms
extends RefCounted
const SPACING:=78000.
const PERIOD:=6600.
const LIFETIME:=6000.
const SOUND_RANGE:=55000.
const CLOUD_INNER:=.62
const CLOUD_OUTER:=2.25
const RAIN_INNER:=.35
const RAIN_OUTER:=1.
var revision:=0
var seed_value:=1691
var policies:Array=[[-1e20,.65]]
var cache:Dictionary={}
func set_probability(t:float,probability:float)->void:
	var p:=clampf(probability,0.,1.)
	if p==float(policies[-1][1]):return
	revision+=1
	if t==float(policies[-1][0]):policies[-1]=[t,p]
	elif p!=float(policies[-1][1]):policies.append([t,p])
	cache.clear()
func probability_at(t:float)->float:
	for i in range(policies.size()-1,-1,-1):
		if t>=policies[i][0]:return policies[i][1]
	return policies[0][1]
const Map=preload("res://addons/atmosphere_forge/voyage/geography.gd")
const MAX_LIFE:=8100.
const TOP:=(Map.ORIGIN.x-90.)*Map.M_PER_DEGREE
const BOTTOM:=(Map.ORIGIN.x+90.)*Map.M_PER_DEGREE
var epoch_jd:=2338000.0:
	set(value):
		if epoch_jd!=value:
			epoch_jd=value
			revision+=1
			cache.clear()
static var rings:Dictionary={}

static func ring(z:int)->Dictionary:
	if rings.has(z):return rings[z]
	var lower:=maxf(z*SPACING,TOP)
	var upper:=minf((z+1)*SPACING,BOTTOM)
	var lat:float=Map.ORIGIN.x-(upper+lower)*.5/Map.M_PER_DEGREE
	var regional:=Map.heritage(Vector2(lat,Map.ORIGIN.y))
	var count:=maxi(1,roundi(lerpf(TAU*Map.R*cos(deg_to_rad(lat)),Map.WIDTH,regional)/SPACING))
	var stride:=SPACING if regional==1. else Map.WIDTH/count
	var row:={"lo":lower,"hi":upper,"count":count,"stride":stride}
	rings[z]=row
	return row

func descriptor(x:int,z:int,slot:int)->Dictionary:
	z=clampi(z,floori(TOP/SPACING),floori(BOTTOM/SPACING))
	var row:=ring(z)
	var half_count:=floori(row.count*.5)
	x=posmod(x+half_count,row.count)-half_count
	var key:=Vector3i(x,z,slot)
	if cache.has(key):return cache[key]
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector4i(seed_value,x,z,slot))
	var birth:=slot*PERIOD+rng.randf_range(0.,2000.)
	var jitter:=Vector2(rng.randf_range(.23,.77),rng.randf_range(.23,.77))
	var origin:=(Vector2(x,z)+jitter)*SPACING
	if row.stride!=SPACING:origin=Vector2((x+jitter.x)*row.stride,lerpf(row.lo,row.hi,jitter.y))
	var geo:=Map.geographic(origin)
	var heritage:=Map.heritage(geo)
	# Sample the complete tile outside the original chart. Restricted birth
	# positions otherwise leave persistent rain shadows at arbitrary tile corners.
	if heritage<1.:
		var offset:=(jitter-Vector2.ONE*.23)/.54
		var uniform_origin:=Vector2((x+offset.x)*row.stride,lerpf(row.lo,row.hi,offset.y))
		origin=uniform_origin.lerp(origin,heritage)
		geo=Map.geographic(origin)
	var turn:=rng.randf_range(-.48,.48)
	var course:=lerp_angle(.18,2.76,smoothstep(22.,39.,geo.x))+turn
	var speed:=rng.randf_range(4.,8.)
	var track:=Vector2(-cos(course),sin(course))*speed
	var roll:=rng.randf()
	var intensity:=rng.randf_range(.5,1.)
	var variation:=rng.randi()
	var climate:=ForgeAtlanticClimate.monthly(geo,epoch_jd+birth/86400.)
	var prevailing:=Vector2(climate.normal.x,climate.normal.y)
	var wander:=Vector2.from_angle(rng.randf()*TAU)*2.4
	var steering:=(prevailing.rotated(turn*.6)*.83+wander).limit_length(10.)
	track=steering.lerp(track,heritage)
	# Keep original Atlantic strike schedules while broadening the size and life
	# distribution elsewhere. The player's probability is tested once at birth.
	var convective:float=climate.convective
	var wet_scale:=clampf(sqrt(climate.rain_mm_day/2.25),.08,2.65)
	var extent:=lerpf(wet_scale,1.,heritage)
	var wet:=roll<probability_at(birth)
	var duration:=lerpf(rng.randf_range(3000.,6600.)+1500.*(1.-convective),LIFETIME,heritage)
	var electric:=rng.randf()<lerpf(.025+.945*convective,1.,heritage)
	var radius:=Vector2(15200.,8800.)*(extent if wet else lerpf(.65,1.,heritage))
	radius.x=minf(42000.,radius.x*(1.+(1.-convective)*.35*(1.-heritage)))
	var cell:={"id":"%s/%s/%s/%s"%[seed_value,x,z,slot],"key":key,"birth":birth,"origin":origin,"velocity":track,"wet":wet,"roll":roll,"intensity":intensity,"seed":variation,"lifetime":duration,"radius":radius,"electric":electric,"convective":convective,"flat":heritage==1.}
	if cache.size()>=24000:
		for old_key in cache.keys().slice(0,750):cache.erase(old_key)
	cache[key]=cell
	return cell

func at_time(c:Dictionary,t:float)->Dictionary:
	var age:float=(t-c.birth)/c.get("lifetime",LIFETIME)
	var growth:=smoothstep(0.,.26,age)*(1.-smoothstep(.65,1.,age))
	var delta:Vector2=c.velocity*(t-c.birth)
	var center:Vector2=c.origin+delta if c.get("flat",true) else Map.travel(c.origin,delta)
	return {"id":c.id,"center":center,"velocity":c.velocity,"strength":growth*c.intensity,"growth":growth,"shelf":c.intensity>.88 and c.wet and c.get("electric",true),"radius":c.get("radius",Vector2(15200,8800))*(.42+.58*growth),"wet":c.wet,"birth":c.birth,"seed":c.seed,"age":age,"lifetime":c.get("lifetime",LIFETIME),"electric":c.get("electric",true),"convective":c.get("convective",1.)}

# Cache broad-phase lists per query region and time bucket. Slots are addressed
# by latitude ring and periodic column, so a seam crossing cannot duplicate a cell.
var neighborhoods:Dictionary={}
var cache_revision:=-1
func nearby(p:Vector2,begin:float,end:float,radius:float)->Array:
	if cache_revision!=revision:
		cache_revision=revision
		neighborhoods.clear()
	var bin_size:=16000.
	var origin:=(p/bin_size).round()*bin_size
	var time0:=floori(begin/600.)
	var time1:=floori(end/600.)
	var key:=Vector4i(roundi(origin.x/bin_size),roundi(origin.y/bin_size),time0,time1)
	if neighborhoods.has(key) and neighborhoods[key].radius>=radius:
		return neighborhoods[key].cells
	var lo:=time0*600.
	var hi:=(time1+1)*600.
	var search:=radius+16000.
	var range_m:=search+MAX_LIFE*10.
	var lat:=deg_to_rad(Map.geographic(origin).x)
	var width:=PI if absf(lat)+range_m/Map.R>=PI*.5 else asin(clampf(sin(range_m/Map.R)/cos(lat),-1.,1.))
	var dx:=maxf(range_m,width*Map.R*Map.COS_REFERENCE)+SPACING*.5
	var canonical:=Map.near_x(origin.x,0.)
	var cells:Array=[]
	for z in range(floori(maxf(TOP,origin.y-range_m)/SPACING),floori(minf(BOTTOM,origin.y+range_m)/SPACING)+1):
		var row:=ring(z)
		var left:=floori((canonical-dx)/row.stride)
		var right:=mini(left+row.count-1,floori((canonical+dx)/row.stride))
		for x in range(left,right+1):
			for slot in range(floori((lo-MAX_LIFE-2000.)/PERIOD),floori(hi/PERIOD)+1):
				var c:=descriptor(x,z,slot)
				if c.birth>hi or c.birth+c.lifetime<lo:continue
				var t:=clampf((lo+hi)*.5,c.birth,c.birth+c.lifetime)
				var center:Vector2=at_time(c,t).center
				if Map.relative(center,origin).length()<=search+(hi-lo)*6.:cells.append(c)
	if neighborhoods.size()>=1024:
		for old_key in neighborhoods.keys().slice(0,32):neighborhoods.erase(old_key)
	neighborhoods[key]={"radius":radius,"cells":cells}
	return cells

func candidates(p:Vector2,begin:float,end:float,padding:int=1)->Array:
	var result:Array=[]
	for c in nearby(p,begin,end,maxf(98000.,padding*SPACING)):
		if c.birth<=end and c.birth+c.lifetime>=begin:result.append(c)
	return result

func local(p:Vector2,t:float)->Dictionary:
	var closest:Dictionary={}
	var best:=0.
	var rain:=0.
	var deck:=0.
	var outflow:=Vector2.ZERO
	for c in nearby(p,t,t,98000.):
		var v:=at_time(c,t)
		var diff:=Map.relative(p,v.center)
		var r:float=(diff/v.radius).length()
		var presence:float=v.strength*(1.-smoothstep(.0,5.,r))*(1.-smoothstep(65000.,80000.,diff.length()))
		if presence>best:
			closest=v
			best=presence
		deck=maxf(deck,v.strength*(1.-smoothstep(CLOUD_INNER,CLOUD_OUTER,r)))
		if v.wet:
			rain=maxf(rain,v.strength*(1.-smoothstep(RAIN_INNER,RAIN_OUTER,r)))
			if r<1.65:
				var flow:=diff if c.flat else Map.transport(diff,v.center,p)
				outflow+=flow.normalized()*v.strength*5.2*smoothstep(.22,.72,r)*(1.-smoothstep(.8,1.65,r))
	return {"cell":closest,"cloud":deck,"rain":rain,"outflow":outflow}

func past_rain(p:Vector2,t:float)->float:
	var result:=0.
	for c in nearby(p,t,t,45000.):
		if not c.wet:continue
		var v:=at_time(c,t)
		var r:float=(Map.relative(p,v.center)/v.radius).length()
		result=maxf(result,v.strength*(1.-smoothstep(RAIN_INNER,RAIN_OUTER,r)))
	return result

static func background(p:Vector2,t:float,pressure:FastNoiseLite)->float:
	var geo:=Map.geographic(p)
	var regional:=Map.heritage(geo)
	var legacy:=pressure.get_noise_2d(Map.near_x(p.x,0.)/176000.+t/41000.,p.y/176000.-14.)
	var n:=Map.arc_noise(geo)/176000.
	return lerpf(pressure.get_noise_3d(n.x+t/41000.,n.y,n.z-14.),legacy,regional)

static func base_cover(cloud_fraction:float,anomaly:float)->float:
	return clampf(.08+.82*cloud_fraction+.26*anomaly,.02,.92)

func cloud_texture(anchor:Vector2i,side:int,step_m:float,t:float,pressure:FastNoiseLite,observer:=Vector2.INF,render_center:=Vector2.INF)->PackedByteArray:
	var job:=cloud_start(anchor,side,step_m,t,pressure,observer,render_center)
	cloud_rows(job,side*side)
	return job.bytes
func cloud_start(anchor:Vector2i,side:int,step_m:float,t:float,pressure:FastNoiseLite,observer:=Vector2.INF,render_center:=Vector2.INF)->Dictionary:
	if not observer.is_finite():observer=Vector2(anchor)*step_m
	if not render_center.is_finite():render_center=observer
	var lower:=anchor-Vector2i(side/2,side/2)
	var upper:=lower+Vector2i(side-1,side-1)
	var cloud:=PackedFloat32Array()
	var rain:=PackedFloat32Array()
	var points:=PackedVector2Array()
	cloud.resize(side*side)
	rain.resize(side*side)
	points.resize(side*side)
	for gz in range(lower.y,upper.y+1):
		for gx in range(lower.x,upper.x+1):
			points[posmod(gz,side)*side+posmod(gx,side)]=Map.travel(observer,Vector2(gx,gz)*step_m-render_center)
	for entry in nearby(observer,t,t,side*step_m*.78+98000.):
		var cell:=at_time(entry,t)
		var center:=render_center+Map.relative(cell.center,observer)
		var radius:Vector2=cell.radius
		var extent:=Vector2.ONE*maxf(radius.x,radius.y)*CLOUD_OUTER*1.04
		var low:=lower.max(Vector2i(((center-extent)/step_m).floor()))
		var high:=upper.min(Vector2i(((center+extent)/step_m).ceil()))
		for gz in range(low.y,high.y+1):
			for gx in range(low.x,high.x+1):
				var index:=posmod(gz,side)*side+posmod(gx,side)
				var distance:float=(Map.relative(points[index],cell.center)/radius).length()
				cloud[index]=maxf(cloud[index],cell.strength*(1.-smoothstep(CLOUD_INNER,CLOUD_OUTER,distance)))
				if cell.wet:rain[index]=maxf(rain[index],cell.strength*(1.-smoothstep(RAIN_INNER,RAIN_OUTER,distance)))
	var bytes:=PackedByteArray()
	bytes.resize(side*side*4)
	ForgeAtlanticClimate.initialize_grid()
	var blend:=ForgeAtlanticClimate.month_weights(epoch_jd+t/86400.)
	return {"bytes":bytes,"points":points,"cloud":cloud,"rain":rain,"blend":blend,"pressure":pressure,"t":t,"cursor":0}
func cloud_rows(job:Dictionary,count:int):
	var bytes:PackedByteArray=job.bytes
	var points:PackedVector2Array=job.points
	var end:=mini(job.cursor+count,points.size())
	var cloud:PackedFloat32Array=job.cloud
	var rain:PackedFloat32Array=job.rain
	var t:float=job.t
	var pressure:FastNoiseLite=job.pressure
	var blend=job.blend
	for index in range(job.cursor,end):
		var m:=points[index]
		var climate:=ForgeAtlanticClimate.cloud(Map.geographic(m),blend)
		var cover:=base_cover(climate,background(m,t,pressure))
		bytes[4*index]=roundi(255.*clampf(cover+.78*cloud[index],0.,1.))
		bytes[4*index+1]=roundi(255.*rain[index])
		bytes[4*index+2]=roundi(255.*cloud[index])
	job.cursor=end;job.bytes=bytes

func events(p:Vector2,begin:float,end:float)->Array:
	var found:Array=[]
	if end<=begin:return found
	for c in nearby(p,begin,end,98000.):
		if not c.electric or not c.wet or c.intensity<.64:continue
		var period:float=lerpf(112.,58.,c.intensity)
		var first:=maxi(0,floori((begin-c.birth)/period))
		var last:=mini(ceili(c.lifetime/period),floori((end-c.birth)/period))
		for k in range(first,last+1):
			var rng:=RandomNumberGenerator.new()
			rng.seed=hash(Vector2i(c.seed,k))
			var t:float=c.birth+period*(k+rng.randf_range(.15,.85))
			if t<=begin or t>end:continue
			var v:=at_time(c,t)
			if v.strength<.45:continue
			var offset:Vector2=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*v.radius*.64
			var src:=Map.travel(v.center,offset)
			if Map.relative(src,p).length()>SOUND_RANGE:continue
			var kind:=rng.randi_range(0,2)
			var top:=Vector3(src.x,rng.randf_range(2600,4700),src.y)
			var tip:=Map.travel(src,Vector2(rng.randf_range(-1800,1800),rng.randf_range(-1900,1900)))
			var foot:=Vector3(tip.x,0.,tip.y)
			foot.y=0. if kind==0 else rng.randf_range(3000,5400)
			found.append({"id":c.id+"/"+str(k),"storm_id":c.id,"time":t,"kind":kind,"source":top,"end":foot,"energy":rng.randf_range(.72,1.18),"variation_seed":rng.randi()})
	found.sort_custom(func(a,b):return a.time<b.time if a.time!=b.time else a.id<b.id)
	return found
