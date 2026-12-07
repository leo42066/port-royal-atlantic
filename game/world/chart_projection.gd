extends RefCounted
# The navigation grid is Mercator north of 10° and uses the world's southern chart extension below it.
static func point(latitude:float,longitude:float)->Vector2:
	var northing:=34530.-2000.*rad_to_deg(asinh(tan(deg_to_rad(latitude)))) if latitude>=10. else 14428.+(10.-latitude)*2224.
	return Vector2(152270.+2000.*longitude,northing)
