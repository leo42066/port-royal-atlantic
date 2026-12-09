extends RefCounted

# Lengths in centimetres, mass in grams. Limits are for catches on this pole.
# Shape, back colour and flank colour also drive the visible hooked fish.
const ORIGINAL = {
	"Lake trout":[5,24.,65.,280,2500,1.3,"salmon","526655","b8bca4"],
	"Yellow perch":[3,16.,34.,80,550,.9,"porgy","a6943d","e8cd72"],
	"Walleye":[5,23.,60.,240,1700,1.32,"salmon","7a7855","e0d19a"],
	"Channel catfish":[4,25.,63.,300,2100,1.25,"salmon","646966","c2c8ae"],
	"Pacific herring":[2,16.,30.,75,270,.77,"herring","566f79","cbd1ce"],
	"Pacific cod":[5,25.,68.,260,2400,1.38,"salmon","66735f","cad0ac"],
	"Atlantic cod":[5,24.,64.,240,2300,1.35,"salmon","707459","cac8a6"],
	"Atlantic bluefin tuna":[12,44.,86.,1300,9800,2.45,"mack","3c5468","c2c8bf"],
	"Pacific bluefin tuna":[12,43.,84.,1250,9200,2.4,"mack","3b536a","b9c4c4"],
	"Yellowfin tuna":[9,38.,79.,1100,6800,2.13,"mack","3d696f","d7c175"],
	"European anchovy":[1,10.,18.,15,65,.52,"herring","677c82","c0c8ca"],
	"Flying fish":[3,16.,32.,90,390,.91,"halfbeak","3c7d91","c1d6d6"],
	"Ballyhoo": [1, 16., 30., 30, 150, .58, "halfbeak", "486b68", "c1cfc1"],
	"Lane snapper": [3, 18., 34., 100, 600, .96, "snapper", "9d645a", "e9bd90"],
	"Bar jack": [4, 22., 38., 140, 760, 1.28, "jack", "3b6368", "b9ccc1"],
	"Atlantic chub mackerel": [2, 19., 37., 75, 490, .88, "mackerel", "376864", "bbc7b8"],
	"Atlantic mackerel": [3, 20., 38., 90, 590, 1.04, "mackerel", "405c72", "c1cbd1"],
	"Atlantic herring": [1, 15., 28., 35, 205, .65, "herring", "446671", "ced5cb"],
	"Scup": [2, 15., 32., 65, 610, .9, "porgy", "5d6662", "c5c4b6"],
	"Black sea bass": [4, 18., 36., 95, 730, 1.18, "bass", "314b4d", "728b86"],
	"Mahi-mahi": [5, 36., 54., 300, 1250, 1.48, "dolphinfish", "297966", "cfbc4e"]
}
const Expansion=preload("res://fishing/expansion.json")
static var SPECIES:Dictionary=build_catalog()
static func build_catalog()->Dictionary:
	var catalog:=ORIGINAL.duplicate(true)
	for name in Expansion.data.species:
		var fish:Dictionary=Expansion.data.species[name]
		catalog[name]=[fish.silver,fish.cm[0],fish.cm[1],fish.grams[0],fish.grams[1],fish.strength,fish.shape,fish.colors[0],fish.colors[1]]
	return catalog

const LEGACY = {"Sprat":1,"Herring":2,"Mackerel":3,"Bonito":4,"Tuna":5,"Anchovy":1,"Sardine":2,"Snapper":3,"Grouper":4,"Wahoo":5}

const Terms=preload("res://fishing/tackle_data.json")
static func price(species:String,cooked:=false)->int:
	var info:Dictionary=Terms.data.species.get(species,{})
	if not info.is_empty():return int(info.grilled if cooked else info.raw)
	return int(LEGACY.get(species,1))+(2 if cooked else 0)

# Only for a compatible fishery counter. A general merchant never calls this path.
static func specialist(e,port:int,item:Dictionary,stock:int,capacity:int)->int:
	if item.get("cooked",true) or stock<0 or stock>=capacity:return 0
	if item.species not in Terms.data.specialists.get(e.atlas.ports[port].name,[]):return 0
	for band in Terms.data.bands:
		if stock*100<capacity*band[0]:
			return e.merchant_price(maxi(1,roundi(Terms.data.species[item.species].special*band[1])),port,false)
	return 0

# Legacy food units are deliberately independent of market quotes.
static func food_units(species:String) -> int:
	if Expansion.data.species.has(species):return int(Expansion.data.species[species].silver)
	return int(preload("res://career/trial_balance.json").data.fish_base_silver.get(species,LEGACY.get(species,1)))

static func population(port:int, depth:float, offshore:bool) -> Dictionary:
	if port>=12:
		if offshore: return {"Atlantic mackerel":6., "Atlantic herring":4., "Atlantic chub mackerel":2.}
		return {"Atlantic herring":4., "Scup":5. if depth<12. else 2., "Black sea bass":2. if depth<9. else .3, "Atlantic mackerel":2.}
	if port in [10,11]:
		if offshore: return {"Atlantic chub mackerel":8., "Mahi-mahi":1.}
		return {"Black sea bass":3., "Scup":4., "Atlantic chub mackerel":2., "Ballyhoo":2.}
	if offshore: return {"Atlantic chub mackerel":6., "Mahi-mahi":2.}
	return {"Ballyhoo":6., "Lane snapper":4. if depth<10. else .6, "Bar jack":3.}

static func choose(rng:RandomNumberGenerator, port:int, depth:float, offshore:bool) -> Dictionary:
	return sample_table(rng,population(port,depth,offshore))

static func sample_table(rng:RandomNumberGenerator,table:Dictionary)->Dictionary:
	var total:=0.
	for weight:float in table.values(): total+=weight
	var pick:=rng.randf()*total
	var species:String=table.keys().back()
	for name in table:
		pick-=float(table[name])
		if pick<=0.:
			species=name
			break
	var row:Array=SPECIES[species]
	var size:=rng.randf()
	return {"species":species,"cm":snappedf(lerpf(row[1],row[2],size),.1),
		"grams":roundi(lerpf(row[3],row[4],pow(size,1.65))),"power":float(row[5])*(.82+.36*size)}
