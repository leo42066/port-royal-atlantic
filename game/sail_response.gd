extends RefCounted
# Shared player and NPC sail force and target speed, in chart metres/second.
static func drive(sloop:bool,apparent_angle:float,true_angle:float)->float:
	if sloop:
		return smoothstep(deg_to_rad(27.),deg_to_rad(54.),true_angle)*(1.-.17*smoothstep(2.18,PI,true_angle))
	return smoothstep(.46,1.1,apparent_angle)*(1.-.17*smoothstep(2.18,PI,apparent_angle))
static func target(length:float,wind:float,pressure:float,hoist:float,trim_efficiency:float,fill:float)->float:
	return (4.7+sqrt(length)*.21)*clampf(pow(wind/6.3,.66),0.,1.36)*pressure*hoist*trim_efficiency/(1.+.18*fill+.90*pow(maxf(0.,fill-.85),1.55))
