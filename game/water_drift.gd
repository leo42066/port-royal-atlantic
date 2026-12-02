extends RefCounted

# All ocean detail textures repeat after 1000 metres in each world axis.
# Keep sub-frame motion in doubles, including across a save and resume.
const PERIOD_METRES := 1000.0
const DETAIL_MPS := 0.14
var east := 0.0
var south := 0.0

func advance(seconds:float, bearing:float):
	var travel := seconds * DETAIL_MPS
	east = wrapf(east - sin(bearing)*travel, -PERIOD_METRES*.5, PERIOD_METRES*.5)
	south = wrapf(south + cos(bearing)*travel, -PERIOD_METRES*.5, PERIOD_METRES*.5)

func offset() -> Vector2:
	return Vector2(east,south)

func snapshot() -> PackedFloat64Array:
	return PackedFloat64Array([east,south])

func restore(values:PackedFloat64Array):
	east = values[0] if values.size()==2 else 0.0
	south = values[1] if values.size()==2 else 0.0
