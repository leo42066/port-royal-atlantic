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

static func population(zone:String,depth:float,offshore:bool,month:int)->Dictionary:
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
			return table
		"Tropical Pacific","Indian Ocean","South Pacific","Southern Atlantic":
			return {"Yellowfin tuna":3. if offshore else .05,"Mahi-mahi":3. if offshore else .15,"Ballyhoo":4.,"Atlantic chub mackerel":0. if "Pacific" in zone or zone=="Indian Ocean" else 2.,"Flying fish":4.}
	return {"Mahi-mahi":4. if offshore else .22,"Yellowfin tuna":2. if offshore else .02,"Ballyhoo":4.,"Lane snapper":5. if depth<25. else .5,"Bar jack":3.}

const Expansion=preload("res://fishing/expansion.json")

static func coastal_population(lat:float,lon:float,depth:float,offshore:bool,month:int)->Dictionary:
	var zone:=region(lat,lon)
	var table:=population(zone,depth,offshore,month)
	if zone in ["Great Lakes","Mississippi","St. Lawrence"]:return table
	var grounds:Dictionary={}
	for name in Expansion.data.grounds:
		for rect in Expansion.data.grounds[name]:
			if lat>=rect[0] and lat<=rect[1] and lon>=rect[2] and lon<=rect[3]:
				grounds[name]=true
				break
	for name in Expansion.data.species:
		var row:Dictionary=Expansion.data.species[name]
		if depth<row.depth[0] or depth>row.depth[1]:continue
		for ground in row.grounds:
			if grounds.has(ground):
				var seasonal:=1.0 if row.peak.is_empty() or float(month) in row.peak else .35
				table[name]=float(row.weights[int(offshore)])*seasonal
				break
	return table

static func zone_at(port:Dictionary)->String:
	return region(port.get("lat",0.),port.get("lon",0.))

# Market membership depends on port geography alone. Catch location and reputation
# remain individual to each quote, including fish combined in one inventory stack.
static var market_fish:Dictionary={}
static func local_species(port:Dictionary)->Dictionary:
	var location:=Vector2(port.get("lat",0.),port.get("lon",0.))
	if not market_fish.has(location):
		var resident:Dictionary={}
		for offshore in [false,true]:
			var pool:=coastal_population(location.x,location.y,20. if offshore else 8.,offshore,7)
			for name in pool:
				if float(pool[name])>.15:resident[name]=true
		market_fish[location]=resident
	return market_fish[location]

static func quote(item:Dictionary,port:Dictionary,base:int)->int:
	if not item.has("origin_zone"):return base
	var zone:=zone_at(port)
	var rare:float=0. if local_species(port).has(item.species) else BAL.data.rare_market_bonus
	# Geographic angular separation is continuous at the antimeridian.
	var origin_lat:=deg_to_rad(float(item.get("catch_lat",0.)))
	var market_lat:=deg_to_rad(float(port.get("lat",0.)))
	var lon_gap:=deg_to_rad(float(port.get("lon",0.))-float(item.get("catch_lon",0.)))
	var cosine:=sin(origin_lat)*sin(market_lat)+cos(origin_lat)*cos(market_lat)*cos(lon_gap)
	var distance_degrees:=rad_to_deg(acos(clampf(cosine,-1.,1.)))
	var bonus:float=BAL.data.fish_distance_bonus*clampf(distance_degrees/100.,0.,1.) if zone!=item.origin_zone else 0.
	return maxi(1,roundi(float(base)*(1.+rare+bonus)))

const GUIDE_REGIONS=["Great Lakes","St. Lawrence","Mississippi","Northern Atlantic","Temperate Atlantic","Tropical Atlantic","Southern Atlantic","Baltic","Mediterranean","North Pacific","Tropical Pacific","South Pacific","Indian Ocean"]
const GUIDE_ADVICE={
	"Atlantic bluefin tuna":"Fish offshore. May through October offers the best odds.",
	"Atlantic chub mackerel":"Try the Mediterranean first. Both coastal and offshore water work.",
	"Atlantic cod":"Try deeper water away from the shallows.",
	"Atlantic herring":"Coastal or offshore, any month.",
	"Atlantic mackerel":"Coastal or offshore, any month.",
	"Ballyhoo":"Coastal or offshore. Jamaica is a convenient starting point.",
	"Bar jack":"Fish around Jamaica, near shore or farther out.",
	"Black sea bass":"Stay close to shore in shallow water.",
	"Channel catfish":"Fish the freshwater Mississippi.",
	"European anchovy":"Coastal or offshore in the Mediterranean.",
	"Flying fish":"Coastal or offshore in the listed regions.",
	"Lake trout":"Try deeper freshwater in either region.",
	"Lane snapper":"Try the shallower water around Port Morant.",
	"Mahi-mahi":"Head offshore. Jamaica is a good place to start.",
	"Pacific bluefin tuna":"Fish offshore from May through October for the best odds.",
	"Pacific cod":"Coastal or offshore in the North Pacific.",
	"Pacific herring":"Coastal or offshore in the North Pacific.",
	"Scup":"Stay close to the Temperate Atlantic coast. Shallow water is best.",
	"Walleye":"Try any of the three freshwater regions.",
	"Yellow perch":"Try shallow water in the Great Lakes or St. Lawrence first.",
	"Yellowfin tuna":"Head offshore. It is also possible to catch one near shore."
}

static func guide_rows()->Array:
	var places:={}
	for zone in GUIDE_REGIONS:
		var available:={}
		for offshore in [false,true]:
			for month in [1,7]:
				var table:=population(zone,20. if offshore else 6.,offshore,month)
				for species in table:
					if table[species]>0.:available[species]=true
		for species in available:places.get_or_add(species,[]).append(zone)
	var rows:=[]
	var names:Array=preload("res://fishing/catalog.gd").SPECIES.keys()
	names.sort()
	for species in names:
		if Expansion.data.species.has(species):
			var fish:Dictionary=Expansion.data.species[species]
			var season:PackedStringArray=[]
			for month in fish.peak:season.append(["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"][int(month)-1])
			var side:="Closer to shore" if fish.weights[0]>fish.weights[1] else "Better offshore"
			var tip:="%s · chart depth %d–%d ft · %s"%[side,roundi(fish.depth[0]/.3048),roundi(fish.depth[1]/.3048),"Year-round" if season.is_empty() else "Best "+", ".join(season)]
			rows.append({"name":species,"regions":", ".join(fish.grounds),"tip":tip})
		else:rows.append({"name":species,"regions":", ".join(places[species]),"tip":GUIDE_ADVICE[species]})
	return rows

static func guide_markdown()->String:
	var lines:=PackedStringArray(["# Port Royal Atlantic · Fishing guide","","Equip the fishing pole, face open water and cast. Bait is taken when the line goes out. Hold the pull control during a fight and release it to ease tension.","","Press Esc and choose Fishing Guide to see which species your career has landed. Jamaica is in the Tropical Atlantic. The Great Lakes, St. Lawrence and Mississippi are the freshwater fisheries. All other listed regions are saltwater.","","| Species | Where to fish | Best bet |","| --- | --- | --- |"])
	for row in guide_rows():lines.append("| %s | %s | %s |"%[row.name,row.regions,row.tip])
	return "\n".join(lines)+"\n"
