extends ForgeVoyageMap
var original:=Rect2()
func chart_metres(p:Vector2)->Vector2:
	var lat=rad_to_deg(atan(sinh(deg_to_rad((34530.-p.y)/2000.)))) if p.y<14428. else 10.-(p.y-14428.)/2224.
	var lon=(p.x-152270.)/2000.
	var value=metres(Vector2(lat,lon))
	if not original.grow(12000.).has_point(p):return value
	var edge=maxf(maxf(original.position.x-p.x,original.position.y-p.y),maxf(p.x-original.end.x,p.y-original.end.y))
	return super.chart_metres(p).lerp(value,smoothstep(0.,12000.,edge))
