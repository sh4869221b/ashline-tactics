extends Node3D

# Weather is entirely cosmetic. The storm follows the current roofs, water
# and heights but does not consume the deterministic campaign random stream.
const Board = preload("res://core/board.gd")
const RAIN = preload("res://view/rain.gdshader")
const MIST = preload("res://view/mist.gdshader")
const CORNERS = [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
const SWATCH = [0,2,1,0,3,2]
const SEA = -1.345
var points = PackedVector3Array()
var uv = PackedVector2Array()
var variety = PackedVector2Array()
var indices = PackedInt32Array()
var rng = RandomNumberGenerator.new()
var surface
var revision = -1

func build(state,weather,assets,hue):
	rng.seed = 1717+state.stage
	if weather == "rain":
		_storm(state,assets)
	if weather in ["mist","dawn","rain","rust"]:
		_spray(weather,assets,hue)
	sync(state)

func _quad(point,params):
	var base = points.size()
	for offset in CORNERS:
		points.append(point)
		uv.append(offset)
		variety.append(params)
	for i in SWATCH:
		indices.append(base+i)

func _finish_mesh():
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = variety
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb = AABB(Vector3(-58,-4,-58),Vector3(116,24,116))
	points.clear()
	indices.clear()
	uv.clear()
	variety.clear()
	return mesh

func _show_mesh(mesh,mat,label):
	var obj = MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)

func _storm(state,assets):
	if not assets.has("storm"):
		var dice = RandomNumberGenerator.new()
		dice.seed = 4051
		for i in 2650:
			var p = Vector3(dice.randf_range(-24,24),0,dice.randf_range(-21,21))
			var params = Vector2(dice.randf(),dice.randf())
			_quad(p,params)
			_quad(p+Vector3.UP,params)
		assets.storm = _finish_mesh()
	var mat = ShaderMaterial.new()
	mat.shader = RAIN
	surface = ImageTexture.create_from_image(_surface_map(state.cells))
	mat.set_shader_parameter("surface",surface)
	mat.set_shader_parameter("footprint",Vector2(Board.W,Board.D)*Board.TILE)
	revision = state.destroyed
	_show_mesh(assets.storm,mat,"Wind driven rain")

static func _surface_map(cells):
	var heights = Image.create(Board.W,Board.D,false,Image.FORMAT_RGBA8)
	for k in Board.SIZE:
		var c = cells[k]
		var v = Board.point(k)
		var h = SEA if c.kind == "pool" else Board.STEP*c.level+Board.height_of(c)
		heights.set_pixel(v.x,v.y,Color((h-SEA)/7.0,float(c.inside),0.0))
	return heights

func sync(state):
	if surface != null and revision != state.destroyed:
		revision = state.destroyed
		surface.update(_surface_map(state.cells))

func _spray(weather,assets,hue):
	var thickness = {"rain":0.22,"mist":0.59,"dawn":0.24,"rust":0.16}[weather]
	for side in 4:
		var a = Basis(Vector3.UP,side*PI*0.5)
		for i in range(-3,4):
			var depth = rng.randf_range(19.1,35.1)
			var size = Vector2(rng.randf_range(10.0,19.0),rng.randf_range(2.9,6.9))
			var pos = Vector3(i*7.3,rng.randf_range(-0.95,0.32),-depth)
			if weather=="mist":
				size.y *= 1.61
				pos.y += 0.84
			_quad(a*pos,size)
	var mat = ShaderMaterial.new()
	mat.shader = MIST
	mat.set_shader_parameter("strength",thickness)
	mat.set_shader_parameter("vapor",hue.lightened(0.16))
	mat.set_shader_parameter("billows",assets.grain)
	_show_mesh(_finish_mesh(),mat,"Sea mist")
