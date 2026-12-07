extends RefCounted
const BAL=preload("res://career/trial_balance.json")
# Inland survey coordinates follow the same compressed-water outlines as the chart.
static var fresh_mask:Image
static func region(lat:float,lon:float)->String:
	if lat>29. and lat<51. and lon>=-98. and lon< -59.:
		if fresh_mask==null:
			fresh_mask=Image.new();fresh_mask.load_png_from_buffer(FileAccess.get_file_as_bytes("res://career/inland-waters.map"))
		var point:=Vector2i(floori((lon+98.)*26.),floori((51.-lat)*26.))
		if Rect2i(Vector2i.ZERO,fresh_mask.get_size()).has_point(point):
			var basin:=fresh_mask.get_pixelv(point).r8
			if basin in [1,2,3]:return ["","Great Lakes","Mississippi","St. Lawrence"][basin]
	if lat>53. and lon>9. and lon<32.:return "Baltic"
	if lat>31. and lat<46.5 and lon>=-5.5 and lon<=36.:return "Mediterranean"
	if lon>99. or lon< -115.:
		return "North Pacific" if lat>=24. else ("South Pacific" if lat< -23. else "Tropical Pacific")
	if lon>=30. and lon<105. and lat<31.:return "Indian Ocean"
	if lat>57.:return "Northern Atlantic"
	if lat>32.:return "Temperate Atlantic"
	if lat< -25.:return "Southern Atlantic"
	return "Tropical Atlantic"

static func population(zone:String,depth:float,offshore:bool,month:int,water_c:float)->Dictionary:
	var northern_summer:=month in [5,6,7,8,9,10]
	match zone:
		"Great Lakes","St. Lawrence","Mississippi":
			if zone=="Mississippi":return {"Channel catfish":7.,"Yellow perch":2.,"Walleye":3.}
			return {"Lake trout":5. if depth>15. else 1.,"Yellow perch":7. if depth<20. else 2.,"Walleye":4.}
		"North Pacific":
			return {"Pacific herring":5.,"Pacific cod":3.,"Pacific bluefin tuna":2. if offshore and northern_summer else .01}
		"Mediterranean":
			return {"European anchovy":6.,"Atlantic chub mackerel":3.,"Atlantic bluefin tuna":2. if offshore and northern_summer else .03}
		"Northern Atlantic","Temperate Atlantic","Baltic":
			var table:={"Atlantic herring":5.,"Atlantic cod":3. if depth>12. else 1.,"Atlantic mackerel":3.}
			if zone=="Temperate Atlantic":
				if offshore:
					table["Atlantic bluefin tuna"]=1.8 if northern_summer else .10
				else:
					table["Scup"]=5. if depth<12. else 2.
					table["Black sea bass"]=2. if depth<9. else .3
			if is_finite(water_c) and water_c<7.:table["Atlantic herring"]=8.
			return table
		"Tropical Pacific","Indian Ocean","South Pacific","Southern Atlantic":
			return {"Yellowfin tuna":3. if offshore else .05,"Mahi-mahi":3. if offshore else .15,"Ballyhoo":4.,"Atlantic chub mackerel":0. if "Pacific" in zone or zone=="Indian Ocean" else 2.,"Flying fish":4.}
	return {"Mahi-mahi":4. if offshore else .22,"Yellowfin tuna":2. if offshore else .02,"Ballyhoo":4.,"Lane snapper":5. if depth<25. else .5,"Bar jack":3.}

static func zone_at(port:Dictionary)->String:
	return region(port.get("lat",0.),port.get("lon",0.))

static func quote(item:Dictionary,port:Dictionary,base:int,shortage:=0.)->int:
	if not item.has("origin_zone"):return base
	var zone:=zone_at(port)
	var local:=population(zone,20.,true,7,NAN)
	var coast:=population(zone,8.,false,7,NAN)
	var rare:float=0. if maxf(float(local.get(item.species,0.)),float(coast.get(item.species,0.)))>.15 else BAL.data.rare_market_bonus
	# Geographic angular separation is continuous at the antimeridian.
	var origin_lat:=deg_to_rad(float(item.get("catch_lat",0.)))
	var market_lat:=deg_to_rad(float(port.get("lat",0.)))
	var lon_gap:=deg_to_rad(float(port.get("lon",0.))-float(item.get("catch_lon",0.)))
	var cosine:=sin(origin_lat)*sin(market_lat)+cos(origin_lat)*cos(market_lat)*cos(lon_gap)
	var distance_degrees:=rad_to_deg(acos(clampf(cosine,-1.,1.)))
	var bonus:float=BAL.data.fish_distance_bonus*clampf(distance_degrees/100.,0.,1.) if zone!=item.origin_zone else 0.
	bonus+=float(BAL.data.fish_shortage_bonus)*clampf(shortage,0.,1.)
	return maxi(1,roundi(float(base)*(1.+rare+bonus+(BAL.data.salted_bonus if item.get("salted",false) else 0.))))
