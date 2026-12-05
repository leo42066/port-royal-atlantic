extends Node3D
# Sparse, fixed ice fields in the western North Atlantic. Cell seed is stable
# across save/reload. No markers and no spawn near a berth.
const CELL=1100.
var tile=Vector2i(-9999,-9999)
var field:Dictionary={}
func region(p:Vector2)->bool:
	var lon=(p.x-152270.)/2000.
	var lat=rad_to_deg(atan(sinh(deg_to_rad((34530.-p.y)/2000.))))
	return lat>44. and lat<73. and lon> -64. and lon<(-40.+clampf(lat-48.,0.,15.))
func stream(p:Vector2,a):
	var center:=Vector2i((p/CELL).floor())
	if tile==center:return
	tile=center
	for cell:Vector2i in field.keys():
		if maxi(absi(cell.x-center.x),absi(cell.y-center.y))>3:
			field[cell].mesh.queue_free()
			field.erase(cell)
	for z in range(-3,4):
		for x in range(-3,4):
			var k:=center+Vector2i(x,z)
			if field.has(k) or not region(Vector2(k)*CELL):continue
			var rng=RandomNumberGenerator.new()
			rng.seed=posmod(k.x*77123717+k.y*27644473,2147483629)
			if rng.randf()>.12:continue
			var point=(Vector2(k)+Vector2(rng.randf(),rng.randf()))*CELL
			if a.height_at(point)>-8. or point.distance_to(a.ports[a.nearest(point)].p)<660.:continue
			var r=rng.randf_range(5.5,19.)
			var h=r*rng.randf_range(.43,1.15)
			var shape:=SurfaceTool.new();shape.begin(Mesh.PRIMITIVE_TRIANGLES)
			var last=PackedVector3Array()
			for row in 5:
				var ring=PackedVector3Array()
				for j in 16:
					var theta=TAU*j/16.
					var radius=r*[.72,1.,.86,.47,.0][row]*rng.randf_range(.84,1.07)
					var y:float=[-4.,.5,h*.27,h*.69,h][row]
					if row in [2,3]:y*=rng.randf_range(.75,1.18)
					ring.append(Vector3(radius*cos(theta)+row*r*.075,y,radius*.72*sin(theta)))
				if row:
					for j in 16:
						var n=(j+1)%16
						var triangle=[last[j],last[n],ring[j]]
						if row<4:triangle.append_array([ring[j],last[n],ring[n]])
						for v:Vector3 in triangle:
							shape.set_color(Color(.28,.63,.74).lerp(Color(.89,.96,1.),smoothstep(-.5,h*.67,v.y)))
							shape.add_vertex(v)
				last=ring
			shape.generate_normals()
			var m=MeshInstance3D.new();m.mesh=shape.commit()
			var mat=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.roughness=.42;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.material_override=mat;m.position=Vector3(point.x,0,point.y)
			add_child(m)
			field[k]={"point":point,"mesh":m,"radius":r}
func blocked(old:Vector2,p:Vector2)->bool:
	for part in field.values():
		var q:Vector2=part.point
		var v=(p-q)*Vector2(1.,1.28)
		if v.length()<float(part.radius)+2. and v.length_squared()<((old-q)*Vector2(1.,1.28)).length_squared():return true
	return false
