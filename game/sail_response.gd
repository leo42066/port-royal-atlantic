extends RefCounted
const HULLS=preload("res://art/atlantic_fleet/ships.json")
const FLEET=preload("res://fleet.gd")
static func spec(hull:int)->Dictionary:
	return HULLS.data.get(FLEET.KINDS[hull],{})
static func speed_step(hull:int,speed:float,wind:float,pressure:float,canvas:float,efficiency:float,fill:float,dt:float,anchor:=false)->float:
	var rig:=spec(hull)
	var length:float=FLEET.LENGTH[hull]
	var goal:=target(length,wind,pressure,canvas,efficiency,fill)*float(rig.get("speed",1.))
	var seconds:float=(7.+length*.19+fill*4.)*rig.get("inertia",1.)
	if hull==0 and not anchor and goal<speed:seconds*=2.7
	return lerpf(speed,0. if anchor else goal,1.-exp(-dt/seconds))
static func rudder(hull:int,speed:float,fill:float)->float:
	return (.074+.245*clampf(speed/2.9,0.,1.))*sqrt(10.5/FLEET.LENGTH[hull])*float(spec(hull).get("turn",1.))/(1.+.20*fill)

# Shared player and NPC sail force and target speed, in chart metres/second.
static func drive(sloop:bool,apparent_angle:float,true_angle:float)->float:
	if sloop:
		return smoothstep(deg_to_rad(27.),deg_to_rad(54.),true_angle)*(1.-.17*smoothstep(2.18,PI,true_angle))
	return smoothstep(.46,1.1,apparent_angle)*(1.-.17*smoothstep(2.18,PI,apparent_angle))
static func target(length:float,wind:float,pressure:float,hoist:float,trim_efficiency:float,fill:float)->float:
	return (4.7+sqrt(length)*.21)*clampf(pow(wind/6.3,.66),0.,1.36)*pressure*hoist*trim_efficiency/(1.+.18*fill+.90*pow(maxf(0.,fill-.85),1.55))
