extends RefCounted

# Lengths in centimetres, mass in grams. Limits are for catches on this pole.
# Shape, back colour and flank colour also drive the visible hooked fish.
const SPECIES = {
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
const LEGACY = {"Sprat":1,"Herring":2,"Mackerel":3,"Bonito":4,"Tuna":5,"Anchovy":1,"Sardine":2,"Snapper":3,"Grouper":4,"Wahoo":5}

static func price(species:String) -> int:
	return int(SPECIES[species][0]) if SPECIES.has(species) else int(LEGACY.get(species,1))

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
	var table:=population(port,depth,offshore)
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
