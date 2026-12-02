extends RefCounted
const FOLDER := "res://art/field/profiles/"
static var dimensions: Dictionary
static var meshes := {}

static func bounds_for(species: String) -> Array:
	if dimensions.is_empty():
		dimensions = JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"dimensions.json"))
	return dimensions[species]

static func mesh(species: String) -> Mesh:
	if meshes.has(species): return meshes[species]
	var size = bounds_for(species)
	var span: float = size[0]
	var middle: float = size[1]
	var r := span*0.5
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/field/profile.gdshader")
	mat.set_shader_parameter("plant_color",load(FOLDER+species+"-color.res"))
	mat.set_shader_parameter("plant_normal",load(FOLDER+species+"-normal.res"))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*span
	quad.center_offset = Vector3.UP*middle
	quad.custom_aabb = AABB(Vector3(-r,middle-r,-r),Vector3.ONE*span)
	quad.material = mat
	meshes[species] = quad
	return quad

# Keep both LOD groups centered on exactly the same volume so their distance
# tests agree even for asymmetric trees and nonuniform instance scales.
static func batch_bounds(species: String, transforms: Array) -> AABB:
	var size := bounds_for(species)
	var box := AABB()
	for i in transforms.size():
		var t: Transform3D = transforms[i]
		var scale := t.basis.get_scale().abs()
		var radius := float(size[0])*0.5*maxf(scale.x,maxf(scale.y,scale.z))
		var center := t * Vector3(0,size[1],0)
		var plant := AABB(center-Vector3.ONE*radius,Vector3.ONE*2.*radius)
		box = plant if i==0 else box.merge(plant)
	return box
