class_name ForgeVoyageWeather
extends RefCounted
## One host clock. Samples do not modify the timeline. Horizontal axes point east and south.
const SCHEMA:=2
var seed_value:int
var epoch_jd:float
var seconds:=0.
var paused:=false
var storms:=ForgeVoyageStorms.new()
var pressure:=FastNoiseLite.new()
var gusts:=FastNoiseLite.new()
var climate_history:Array=[]
func initialize(seed_id:int,utc_jd:float,probability:=.65)->void:
	seed_value=seed_id;epoch_jd=utc_jd;seconds=0.;paused=false
	storms.revision+=1
	storms.seed_value=seed_id;storms.policies=[[-1e20,clampf(probability,0.,1.)]];storms.cache.clear()
	pressure.seed=seed_id;pressure.frequency=1.;pressure.fractal_octaves=2
	gusts.seed=seed_id^0x54ad;gusts.frequency=1.;gusts.fractal_octaves=2
	climate_history=[[-1e20,0.,0.]]
func advance_to(elapsed_seconds:float)->bool:
	if paused or not is_finite(elapsed_seconds) or elapsed_seconds<seconds:return false
	seconds=elapsed_seconds
	return true
func utc(t:float)->float:return epoch_jd+t/86400.
func conditions_preference(temperature_offset:float,cover_offset:float)->void:
	# Blend a new art direction over ten minutes and retain previous history.
	var old:=preference(seconds)
	climate_history.append([seconds,clampf(temperature_offset,-12.,12.),clampf(cover_offset,-.35,.35),old.x,old.y])
func preference(t:float)->Vector2:
	for i in range(climate_history.size()-1,0,-1):
		var k:Array=climate_history[i]
		if t>=k[0]:return Vector2(k[3],k[4]).lerp(Vector2(k[1],k[2]),smoothstep(k[0],k[0]+600.,t))
	return Vector2.ZERO
func sky_at(p:Vector2,t:float)->Dictionary:
	var geo:=ForgeVoyageMap.geographic(p)
	var jd:=utc(t)
	var sky:=ForgeAstronomy.evaluate(jd,geo.x,geo.y)
	var elev:=rad_to_deg(asin(clampf(sky.sun.y,-1.,1.)))
	sky.merge({"solar_elevation_deg":elev,"utc_jd":jd,"latitude":geo.x,"longitude":geo.y,"solar_hour":fposmod(jd+.5+geo.y/360.,1.)*24.,"twilight":clampf(inverse_lerp(-18.,0.,elev),0.,1.),"lamp_darkness":1.-smoothstep(-6.,1.,elev),"daylight":smoothstep(-1.8,4.6,elev)})
	return sky
func _wind(p:Vector2,t:float,height:float,n:Vector3,front:Dictionary)->Dictionary:
	var geo:=ForgeVoyageMap.geographic(p)
	var q:Vector2=(p-Vector2(5.,-2.1)*t)/230000.
	var zonal:=smoothstep(22.,39.,absf(geo.x))
	var wave:=pressure.get_noise_2d(q.x+33.,q.y-16.)
	var angle:float=atan2(n.y,n.x)
	# Monthly vector normals lose speed as weather systems change direction.
	# Use their heading and an instantaneous weather regime in weak-mean areas.
	var mean_vec:=Vector2(n.x,n.y)
	var ridge_dir:=lerp_angle(2.96 if geo.x>=0. else -2.82,-.50 if geo.x>=0. else .28,smoothstep(24.,39.,absf(geo.x)))+.87*wave
	angle=lerp_angle(ridge_dir,angle,smoothstep(.7,4.2,mean_vec.length()))
	angle+=wave*(.49+1.15*zonal)
	var speed:=2.0+.78*mean_vec.length()+3.1*zonal+2.4*pressure.get_noise_2d(q.x-18.,q.y+27.)
	# Drifting pressure centres have a finite, weak-gradient core. Speeds can reach zero.
	# Weak-gradient pockets evolve within the broad pressure field.
	var anomaly:=pressure.get_noise_3d(q.x*1.48,q.y*1.48,t/2100.)
	var ridge:=smoothstep(.19,.62,anomaly)*exp(-pow((absf(geo.x)-30.)/8.4,2.))
	var flow:=Vector2.from_angle(angle)*speed*(1.-ridge)+Vector2(front.outflow)
	var shear:=clampf(log((maxf(1.,height)+.03)/.03)/log(10.03/.03),.45,1.55)
	var sustained:=flow*shear
	# Use a steady translation for gust texture coordinates. Multiplying
	# elapsed career time by a changing vector amplified tiny wind changes.
	var adv:Vector2=(p-Vector2(5.,-2.1)*t)/4800.
	var gust:float=gusts.get_noise_3d(adv.x,adv.y,t/97.)*(.45+.12*sustained.length()+front.rain*3.)
	var velocity:Vector2=sustained+Vector2.from_angle(angle+.18)*gust
	return {"wind_ms":Vector3(velocity.x,0.,velocity.y),"sustained_vector_ms":Vector3(sustained.x,0.,sustained.y),"sustained_ms":sustained.length(),"gust_ms":gust,"gust_departure_ms":velocity.length()-sustained.length(),"wind_from_deg":fposmod(rad_to_deg(atan2(-velocity.x,velocity.y)),360.),"sample_height_m":height,"ridge_factor":ridge}
func wind_at(p:Vector2,t:float,height:=10.)->Dictionary:
	return _wind(p,t,height,ForgeAtlanticClimate.normals(ForgeVoyageMap.geographic(p),utc(t)),storms.local(p,t))
func sample(p:Vector2,t:float,height:=10.,surface_history:=true)->Dictionary:
	var geo:=ForgeVoyageMap.geographic(p)
	var climate:=ForgeAtlanticClimate.normals(geo,utc(t))
	var front:=storms.local(p,t)
	var w:=_wind(p,t,height,climate,front)
	var pref:=preference(t)
	var anomaly:=pressure.get_noise_2d(p.x/176000.+t/41000.,p.y/176000.-14.)
	var solar_hour:=fposmod(utc(t)+.5+geo.y/360.,1.)*24.
	var temp:float=climate.z+pref.x+(2.+4.*smoothstep(25.,43.,geo.x))*anomaly+2.3*cos((solar_hour-15.)*TAU/24.)-front.rain*1.8-.0065*maxf(0.,height-2.)
	var rate:float=front.rain*front.rain*23.
	var liquid:=smoothstep(-.9,1.8,temp)
	var rain:=rate*liquid
	var snow:=rate-rain
	var kind:="Dry"
	if rate>.02:
		kind="Snow" if liquid<.05 else "Sleet" if liquid<.95 else "Drizzle" if rate<.5 else "Light rain" if rate<2.5 else "Moderate rain" if rate<7.6 else "Heavy rain"
	var wet:=0.
	if surface_history:
		# Time convolution over a finite 90-minute window, also available offscreen.
		for i in 10:
			var intensity:float=storms.local(p,t-i*600.).rain
			wet+=liquid*intensity*intensity*exp(-i*600./1600.)*.71
	var cloud:=clampf(.31+.27*anomaly+front.cloud*.78+pref.y,0.,1.)
	var fog:=clampf(.03+front.rain*.55+maxf(0.,anomaly)*.09,0.,1.)
	w.merge({"temperature_c":temp,"precipitation_type":kind,"precipitation":front.rain,"liquid_mm_h":rain,"snow_water_mm_h":snow,"melt_mm_h":maxf(0.,temp)*.15,"drying_mm_h":maxf(0.,.045+.012*temp+.012*w.sustained_ms)*(1.-front.rain),"wetness":clampf(wet,0.,1.),"cloud_cover":cloud,"instability":front.cloud,"humidity":clampf(.70+front.rain*.28,0.,1.),"fog":fog,"visibility_m":3.912/(.000065+fog*fog*.002+rate*.00009),"storm_stage":"Mature" if front.rain>.32 else "Developing" if front.cloud>.23 else "Quiet","cell":front.cell,"precipitation_mm_h":rate,"pressure_hpa":1016.+anomaly*11.,"julian_day":utc(t),"solar_hour":solar_hour})
	return w
func save_state()->Dictionary:
	return {"version":SCHEMA,"seed":seed_value,"epoch_jd":epoch_jd,"seconds":seconds,"paused":paused,"rain_history":storms.policies.duplicate(true),"preferences":climate_history.duplicate(true)}
func restore(s:Dictionary)->bool:
	if s.get("version")!=SCHEMA or not s.has_all(["seed","epoch_jd","seconds","paused","rain_history","preferences"]):return false
	if typeof(s.seed)!=TYPE_INT or typeof(s.paused)!=TYPE_BOOL or not is_finite(s.epoch_jd) or not is_finite(s.seconds) or s.seconds<0:return false
	for history in [s.rain_history,s.preferences]:
		if not history is Array or history.is_empty():return false
		var previous:float=-INF
		for row in history:
			if not row is Array or row.size()<2:return false
			if not is_finite(row[0]) or row[0]<previous:return false
			previous=row[0]
	for row in s.rain_history:
		if row.size()!=2 or not is_finite(row[1]) or row[1]<0 or row[1]>1:return false
	for i in s.preferences.size():
		var row:Array=s.preferences[i]
		if row.size()!=(3 if i==0 else 5):return false
		for x in row:
			if not is_finite(x):return false
	initialize(s.seed,s.epoch_jd)
	seconds=s.seconds;paused=s.paused;storms.policies=s.rain_history.duplicate(true);climate_history=s.preferences.duplicate(true)
	return true

## Approximate CPU direct transmission for an offscreen surface. GPU receivers
## opt into the two optical-depth textures for material-accurate solar shadows.
func cloud_sun_transmission(p:Vector2,t:float,elevation_m:=0.)->float:
	var solar:Vector3=sky_at(p,t).sun
	if solar.y<=0.:return 0.
	var travel:=maxf(0.,1250.-elevation_m)/maxf(.04,solar.y)
	var along:=p+Vector2(solar.x,solar.z)*travel
	var cover:float=storms.local(along,t).cloud
	return exp(-2.8*cover/maxf(.20,solar.y))
