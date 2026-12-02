extends "res://masonry.gd"

var pier_openings:Array[Vector2]=[]
var building_edge:=false

func register_pier(front:float,x0:float,x1:float,center:float,width:float):
	if x0<=front+.20 and x1>=front+.20:
		pier_openings.append(Vector2(center-width*.5,center+width*.5))

func quay_edge(front:float):
	building_edge=true
	super.quay_edge(front)
	building_edge=false

func rod(material_name:String,a:Vector3,b:Vector3,width:float):
	# Quay fenders protect the exposed wall. Omit the timber, bands and brace
	# together where a pier meets it, leaving the walking planks flush.
	if building_edge:
		for reach:Vector2 in pier_openings:
			if minf(a.z,b.z)-width*.5<=reach.y and maxf(a.z,b.z)+width*.5>=reach.x:return
	super.rod(material_name,a,b,width)
