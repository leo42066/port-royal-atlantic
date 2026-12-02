class_name ForgeRegionalWeather
extends RefCounted
## Fixed step semi-Lagrangian scalar transport on a periodic regional grid.
const N := 24
const CELL := 8000.0
const WIDTH := N*CELL
const STEP := 60.0
var profile: ForgeClimateProfile
var seed_value := 0
var elapsed := 0.0
var ticks := 0
var air := PackedVector4Array() # temperature, humidity, instability, hPa
var water := PackedVector4Array() # cloud, rain, convective charge, wetness
var flow := PackedVector2Array()
var noise := FastNoiseLite.new()
var daily_phase := 0.5
var season := 0.0
var terrain_sampler := Callable() # (x,z) -> Vector2(elevation metres, land fraction)
var terrain := PackedVector2Array()
var basins := PackedFloat32Array()

func index(x: int,z: int) -> int:
	return posmod(z,N)*N+posmod(x,N)

func terrain_at(p: Vector2) -> Vector2:
	if terrain_sampler.is_valid():
		return terrain_sampler.call(p)
	return Vector2(0,1.0-profile.maritime)

func _synoptic(p: Vector2, sec: float) -> Vector4:
	var k := TAU/WIDTH
	var displacement := profile.wind_ms*sec*.63
	var q := (p-displacement-profile.storm_offset_km*1000.0)*k
	var phase := fposmod(seed_value*.013,TAU)
	var r := Vector2(sin(q.x*.5),sin(q.y*.5)).length()
	# Slow recharge and decay of convective forcing travel with the pressure minimum.
	var initial_age := lerpf(.16,.48,profile.rain)
	var lifetime := 9.*3600.+posmod(seed_value,7)*1500.
	var age := fposmod(initial_age+sec/lifetime,1.)
	var life := smoothstep(.03,.36,age)*(1.-smoothstep(.56,.91,age))
	var low := exp(-r*r*7.0)*(.34+.66*life)
	var wave := sin(q.x+.6*sin(q.y+phase))
	var frontal := exp(-pow(wave/.24,2))*profile.front
	return Vector4(1014.0+4.5*cos(q.y+phase)-low*(5+18*profile.instability)+3*wave,low,frontal,wave)

func reset(p: ForgeClimateProfile, world_seed: int) -> void:
	profile=p.duplicate()
	seed_value=world_seed
	noise.seed=world_seed
	noise.frequency=.000032
	elapsed=0.0
	ticks=0
	for a in [air,water,flow,terrain,basins]:
		a.resize(N*N)
	for z in N:
		for x in N:
			var i := index(x,z)
			var pos := Vector2(x,z)*CELL
			var f := _synoptic(pos,0)
			var n := noise.get_noise_2dv(pos)*.16
			terrain[i]=terrain_at(pos)
			air[i]=Vector4(p.temperature_c+f.w*p.front*5-terrain[i].x*.0065,p.humidity+n*.34,p.instability*(.32+.76*f.y),f.x)
			var local_cloud := p.cloud_cover+(n+(f.y-.4)*p.front*.42)*minf(1.,p.cloud_cover*2.4)
			if p.storm_offset_km.length()>1:
				local_cloud*=.26+.74*f.y
			water[i]=Vector4(clampf(local_cloud,0,1),p.rain*(.24+.76*f.y),clampf((p.instability-.46)*2.2,0,1)*f.y,p.rain*.45)
	for z in N:
		for x in N:
			flow[index(x,z)]=_wind(x,z)
			var ring := (terrain[index(x+1,z)].x+terrain[index(x-1,z)].x+terrain[index(x,z+1)].x+terrain[index(x,z-1)].x)*.25
			basins[index(x,z)]=smoothstep(30.,380.,ring-terrain[index(x,z)].x)*terrain[index(x,z)].y

func _wind(x: int,z: int) -> Vector2:
	var grad := Vector2(air[index(x+1,z)].w-air[index(x-1,z)].w,air[index(x,z+1)].w-air[index(x,z-1)].w)*.5
	var hemisphere := 1.0 if profile.latitude>=0 else -1.0
	var coast := Vector2(terrain[index(x+1,z)].y-terrain[index(x-1,z)].y,terrain[index(x,z+1)].y-terrain[index(x,z-1)].y)
	var trade := Vector2(-1.0,-.35*hemisphere)*cos(deg_to_rad(profile.latitude)*2)*profile.maritime
	return (profile.wind_ms+trade+Vector2(grad.y,-grad.x)*hemisphere*1.3-grad*.85+coast*cos(TAU*(daily_phase-.58))*3.5).limit_length(55)

func interp(field: PackedVector4Array,p: Vector2) -> Vector4:
	var g := p/CELL
	var a := Vector2i(floor(g.x),floor(g.y))
	var f := g-Vector2(a)
	return field[index(a.x,a.y)].lerp(field[index(a.x+1,a.y)],f.x).lerp(field[index(a.x,a.y+1)].lerp(field[index(a.x+1,a.y+1)],f.x),f.y)

func tick() -> void:
	elapsed+=STEP
	ticks+=1
	var next_air := air.duplicate()
	var next_water := water.duplicate()
	for z in N:
		for x in N:
			var i := index(x,z)
			var p := Vector2(x,z)*CELL
			var vel := _wind(x,z)
			flow[i]=vel
			var from := p-vel*STEP
			var a := interp(air,from)
			var b := interp(water,from)
			var s := _synoptic(p,elapsed)
			var daily := cos(TAU*(daily_phase-.61))
			var temp_target := profile.temperature_c+daily*lerpf(1.4,6,terrain[i].y)+s.w*profile.front*5-terrain[i].x*.0065+season*2.5
			a.x=lerpf(a.x,temp_target,.012)
			var lift := s.z*.42+s.y*.32+clampf((temp_target-a.x)*.08,-.12,.2)
			a.y=clampf(a.y+(profile.humidity+.07*lift-a.y)*.017-.0009*b.y,0,1)
			a.z=clampf(a.z+(profile.instability*(.25+.9*s.y)+lift*.23-a.z)*.035-b.y*.0035,0,1)
			a.w=lerpf(a.w,s.x,.15)
			var condensation := smoothstep(.54,.96,a.y+lift*.22)
			b.x=clampf(lerpf(b.x,.30*profile.cloud_cover+.70*condensation,.030),0,1)
			b.y=clampf(lerpf(b.y,smoothstep(.65,.95,b.x+.13*a.z)*smoothstep(.64,.92,a.y)*(.28+.72*maxf(a.z,s.z)),.045),0,1)
			b.z=clampf(lerpf(b.z,smoothstep(.35,.80,a.z)*smoothstep(.45,.8,b.x),.025),0,1)
			b.w=clampf(b.w+b.y*.027-(1-b.y)*(.0015+maxf(0,a.x)*.00005),0,1)
			next_air[i]=a
			next_water[i]=b
	air=next_air
	water=next_water

func sample(p: Vector3, fraction_s: float=0.0) -> Dictionary:
	var pos := Vector2(p.x,p.z)
	var a := interp(air,pos)
	var b := interp(water,pos)
	var site := terrain_at(pos)
	var temp := a.x-.0065*(p.y-site.x)
	var rh := clampf(a.y+.000035*(p.y-site.x),.015,1)
	var gamma := log(rh)+17.625*temp/(243.04+temp)
	var dew := 243.04*gamma/(17.625-gamma)
	var cell := pos/CELL
	var ix := floori(cell.x)
	var iz := floori(cell.y)
	var wx := fposmod(cell.x,1)
	var wz := fposmod(cell.y,1)
	var w := flow[index(ix,iz)].lerp(flow[index(ix+1,iz)],wx).lerp(flow[index(ix,iz+1)].lerp(flow[index(ix+1,iz+1)],wx),wz)
	var time := elapsed+fraction_s
	var gust := noise.get_noise_3d(pos.x*.8,pos.y*.8,time*95.0)*(1.1+6*b.z+.13*w.length())
	var shear := log(1.0+maxf(0,p.y-site.x)/12.0)
	var v := w.rotated(.028*shear)*(1+.095*shear)+Vector2(gust,.32*gust)
	var fog := clampf(profile.fog*exp(-elapsed/36000.0)+smoothstep(.88,.995,rh)*(.3+.25*(1-site.y))*(1-smoothstep(2,13,w.length())),0,1)
	var valley := basins[index(ix,iz)]*smoothstep(.76,.98,rh)*(1.-smoothstep(1.5,8.,w.length()))
	fog=clampf(fog+valley*.38*(.5+.5*cos(TAU*(daily_phase-.18))),0,1)
	var kind := "Dry"
	if b.y>.025:
		if b.z>.74 and a.z>.72 and temp<24 and site.y>.27: kind="Hail"
		elif temp<-.8: kind="Snow"
		elif temp<2.2: kind="Sleet"
		elif b.y<.12: kind="Drizzle"
		elif b.y<.3: kind="Light rain"
		elif b.y<.58: kind="Moderate rain"
		elif b.y<.82: kind="Heavy rain"
		else: kind="Torrential rain"
	var stage := "Quiet"
	if b.z>.48 and b.y>.32:stage="Mature"
	elif a.z>.43 and b.x>.42:stage="Growing"
	elif b.y>.12 and a.z<.33:stage="Dissipating"
	return {"storm_stage":stage,"pressure_hpa":a.w,"temperature_c":temp,"humidity":rh,"dew_point_c":dew,"instability":a.z,"cloud_cover":b.x,"precipitation":b.y,"storm_severity":b.z,"wetness":b.w,"fog":fog,"visibility_m":3.912/(.000055+fog*fog*.013+b.y*.0016),"wind_ms":Vector3(v.x,0,v.y),"sustained_ms":w.length(),"gust_ms":gust,"wind_from_deg":fposmod(rad_to_deg(atan2(-v.x,v.y)),360),"precipitation_type":kind,"fog_regime":("Valley fog" if valley>.28 else ("Sea fog" if site.y<.4 else "Ground fog")) if fog>.24 else ("Mist" if fog>.08 else "Clear")}
