extends Node3D

# Short-lived visual effects. Gameplay is already resolved by the time these
# play. The same simulation can run instantaneously without a renderer.
const G = preload("res://view/geometry.gd")
const Board = preload("res://core/board.gd")
const SEA = -1.345
const POWDER = preload("res://view/powder.gdshader")
var deck = []
var grain
var shards = {}
var fragments = []
var rng = RandomNumberGenerator.new()
var cube
var sphere
var palette = {}

func _ready():
	rng.seed = 559
	cube = BoxMesh.new()
	sphere = SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6

func _material(col,lit = false):
	var key = col.to_html()+str(lit)
	if palette.has(key):
		return palette[key]
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.27
	else:
		mat.roughness = 0.9
	palette[key] = mat
	return mat

func _object(mesh,p,mat):
	var particle = MeshInstance3D.new()
	particle.mesh = mesh
	particle.material_override = mat
	particle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particle)
	particle.position = p
	return particle

func flash(p,col,radius,duration,energy = 4.0):
	var light = OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = radius
	light.position = p
	add_child(light)
	var anim = create_tween()
	anim.tween_property(light,"light_energy",0.0,duration)
	anim.tween_callback(light.queue_free)

func ray(a,b,col,duration):
	var g = G.new()
	g.pipe(a,b,0.028,0.044,Color.WHITE,8)
	var mesh = g.spawn(self,_material(col),"Pulse",false)
	flash(a,col,3.5,duration)
	flash(b,col,3.0,duration)
	var anim = create_tween()
	anim.tween_interval(duration)
	anim.tween_callback(mesh.queue_free)

func ripple(p,col,radius,duration):
	var g = G.new()
	var last = Vector3.RIGHT
	for i in range(1,33):
		var angle = float(i)*TAU/32
		var nxt = Vector3(cos(angle),0,sin(angle))
		g.beam(last,nxt,0.019,0.024,Color.WHITE)
		last = nxt
	var ring = g.spawn(self,_material(col),"Ring",false)
	ring.position = p+Vector3.UP*0.13
	ring.scale = Vector3.ONE*0.12
	var anim = create_tween()
	anim.tween_property(ring,"scale",Vector3.ONE*radius,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	anim.tween_callback(ring.queue_free)

func lob(a,b,col,duration):
	var globule = _object(sphere,a,_material(col))
	globule.scale = Vector3.ONE*0.33
	var anim = create_tween()
	anim.tween_method(func(t): globule.position = a.lerp(b,t)+Vector3.UP*4.0*t*(1.0-t)*3.3,0.0,1.0,duration)
	anim.tween_callback(globule.queue_free)

# One batch of soft sheets per source tile. The view shader follows the
# camera and the tween handles age, even with a paused or sped-up game.
func _plume(p,former,pace):
	if grain==null:
		return
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices = PackedVector3Array()
	var corners = PackedVector2Array()
	var seeds = PackedVector2Array()
	var ids = PackedInt32Array()
	var rock = former in ["wall","barrier","pillar"]
	var count = 10 if rock else 6
	for j in count:
		var a = TAU*(j+rng.randf_range(-0.23,0.23))/count
		var r = rng.randf_range(0.18,0.812)
		var v = Vector3(cos(a)*r,rng.randf_range(0.113,1.257 if former=="wall" else 0.721),sin(a)*r)
		var salt = Vector2(rng.randf(),rng.randf())
		var first = vertices.size()
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			vertices.append(v)
			corners.append(corner)
			seeds.append(salt)
		ids.append_array(PackedInt32Array([first,first+2,first+1,first,first+3,first+2]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = seeds
	arrays[Mesh.ARRAY_INDEX] = ids
	var sheet = ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	sheet.custom_aabb = AABB(Vector3(-4,-1,-3.4),Vector3(7.5,6.5,6.8))
	var mat = ShaderMaterial.new()
	mat.shader = POWDER
	mat.set_shader_parameter("grit",grain)
	mat.set_shader_parameter("powder",Color("b2a99c") if rock else Color("838683"))
	mat.set_shader_parameter("density",0.46 if rock else 0.322)
	var node = _object(sheet,p,mat)
	var anim = create_tween()
	anim.tween_method(func(t):mat.set_shader_parameter("age",t),0.0,1.0,(1.57 if rock else 1.21)*pace)
	anim.tween_callback(node.queue_free)

func _shard(j):
	if not shards.has(j):
		var g = G.new()
		g.lathe(Vector3.ZERO,[[-0.31,0.51,0.328],[0.086,0.562,0.402],[0.326,0.329,0.285,0.094]],Color.WHITE,4+j)
		shards[j] = g.mesh()
	return shards[j]

func shatter(p,center,former = "",pace = 1.0):
	var tall = former in Board.BLOCKS
	var tin = former in ["case","freight"]
	var count = (18 if tall else 13) if former else 9
	var palette_key = ["514d46","8c8071","aeaca1","534b41"]
	if tin:
		palette_key = ["6b4035","647375","924c39","3d4346"]
	elif former=="planter":
		palette_key = ["575a36","727b43","898672","4f462f"]
	_plume(p,former,pace)
	for i in count:
		var offset = Vector3(rng.randf_range(-0.58,0.58),rng.randf_range(0.213,2.32 if tall else 0.815),rng.randf_range(-0.52,0.52))
		var spark = i%4 == 0
		var col = Color("ffc279") if spark else Color(palette_key[(i+i/4)%4])
		var fleck = _object(cube if spark else _shard(i%3),p+offset,_material(col,not spark))
		var size = rng.randf_range(0.116,0.519 if tall else 0.374)
		var shape = Vector3(0.027,0.027,0.228) if spark else Vector3(size,size*(0.2 if tin else 0.795),size*0.898)
		fleck.scale = shape
		var away = (p+offset-center).normalized()
		var velocity = away*rng.randf_range(1.543,5.327)+Vector3.UP*rng.randf_range(0.834,3.79)
		var spin = Vector3(rng.randf_range(-8,8),rng.randf_range(-12,12),rng.randf_range(-7,7))
		fragments.append({"obj":fleck,"velocity":velocity,"spin":spin,"size":shape,
			"rest":0.044 if spark else shape.y*0.392,"spark":spark,"pace":maxf(0.15,pace),
			"age":0.0,"life":0.447 if spark else rng.randf_range(1.365,2.054)})

static func floor_height(cells,p):
	var k = Board.at(floori(p.x/Board.TILE+Board.W*0.5),floori(p.z/Board.TILE+Board.D*0.5))
	if k<0 or cells[k].kind=="pool":
		return SEA
	return cells[k].level*Board.STEP+Board.height_of(cells[k])

# Fixed substeps keep fragments above raised streets. A piece reaching an
# exposed quay edge falls into the water instead of bouncing in mid-air.
func _advance(f,dt):
	var current = f.obj.position
	f.velocity.y -= 13.9*dt
	var next = current+f.velocity*dt
	var floor_y = floor_height(deck,next)
	if floor_y+f.rest>next.y:
		var previous = floor_height(deck,current)
		if floor_y-previous>0.19 and current.y<floor_y+f.rest:
			var cross_x = floor_height(deck,Vector3(next.x,current.y,current.z))
			if cross_x>previous+0.19:
				next.x = current.x
				f.velocity.x *= -0.46
			else:
				next.z = current.z
				f.velocity.z *= -0.46
			floor_y = floor_height(deck,next)
		if floor_y==SEA and next.y<=SEA+f.rest:
			return false
		if next.y<floor_y+f.rest and f.velocity.y<0.0:
			next.y = floor_y+f.rest
			f.velocity.y *= -0.329
			f.velocity.x *= 0.634
			f.velocity.z *= 0.634
			f.spin *= 0.583
	f.obj.position = next
	if f.spark:
		var axis = f.velocity.normalized()
		if axis.length_squared()>0.91:
			f.obj.basis = Basis.looking_at(axis,Vector3.UP if absf(axis.y)<0.97 else Vector3.RIGHT)*Basis.from_scale(f.size)
	else:
		f.obj.rotation += f.spin*dt
	return true

func _process(delta):
	for idx in range(fragments.size()-1,-1,-1):
		var f = fragments[idx]
		var remaining = minf(0.28,delta/f.pace)
		f.age += delta/f.pace
		var alive = f.age < f.life
		while remaining>0.0 and alive:
			var dt = minf(1.0/90.0,remaining)
			alive = _advance(f,dt)
			remaining -= dt
		if not alive:
			if f.obj.position.y<SEA+0.182 and not f.spark:
				var p = Vector3(f.obj.position.x,SEA+0.014,f.obj.position.z)
				ripple(p,Color("94b8c2"),0.328,0.276)
			f.obj.queue_free()
			fragments.remove_at(idx)
		elif f.age>f.life-0.282:
			f.obj.scale = f.size*maxf(0.018,(f.life-f.age)/0.282)
