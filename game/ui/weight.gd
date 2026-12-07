extends RefCounted

const GRAMS_PER_POUND := 453.59237
static var metric := false

static func grams(amount:float)->String:
	if metric:
		return "%d g"%roundi(amount) if amount<1000. else "%.2f kg"%(amount/1000.)
	var ounces:=amount*16./GRAMS_PER_POUND
	if ounces<16.:return "%.1f oz"%ounces
	var pounds:=roundi(ounces)/16
	var rest:=roundi(ounces)%16
	return "%d lb"%pounds if rest==0 else "%d lb %d oz"%[pounds,rest]

static func pounds(amount:float)->String:
	return grams(amount*GRAMS_PER_POUND)
