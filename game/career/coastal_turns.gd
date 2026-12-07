extends RefCounted
const SOUNDINGS=preload("res://career/surveyed_turns.json")
static func surveyed(line:PackedVector2Array)->PackedVector2Array:
	var result:=PackedVector2Array()
	for i in line.size():
		if i:
			for row in SOUNDINGS.data:
				var a:=Vector2(row[0][0],row[0][1])
				var b:=Vector2(row[1][0],row[1][1])
				var offset:=Vector2(roundf((line[i].x-b.x)/720000.)*720000.,0.)
				a+=offset;b+=offset
				if (line[i-1].distance_squared_to(a)<.05 and line[i].distance_squared_to(b)<.05) or (line[i-1].distance_squared_to(b)<.05 and line[i].distance_squared_to(a)<.05):
					result.append(Vector2(row[2][0],row[2][1])+offset)
					break
		result.append(line[i])
	return result
