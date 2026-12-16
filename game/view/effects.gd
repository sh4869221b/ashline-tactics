extends Node3D

# Short-lived visual effects. Gameplay is already resolved by the time these
# play. The same simulation can run instantaneously without a renderer.
const G = preload("res://view/geometry.gd")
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

func shatter(p,center,count = 15):
	for i in count:
		var offset = Vector3(rng.randf_range(-0.54,0.54),rng.randf_range(0.25,1.8),rng.randf_range(-0.55,0.55))
		var spark = i%4 == 0
		var col = Color("ffb976") if spark else Color(["514d46","8c8071","aeaca1","56483b"][i%4])
		var fleck = _object(cube,p+offset,_material(col,not spark))
		var size = rng.randf_range(0.08,0.41)
		fleck.scale = Vector3(0.045,0.169,0.044) if spark else Vector3(size,size*0.52,size*0.826)
		var away = (p+offset-center).normalized()
		var velocity = away*rng.randf_range(1.45,4.9)+Vector3.UP*rng.randf_range(1.25,4.6)
		var spin = Vector3(rng.randf_range(-8,8),rng.randf_range(-12,12),rng.randf_range(-7,7))
		fragments.append({"obj":fleck,"velocity":velocity,"spin":spin,"floor":p.y+0.077,
			"age":0.0,"life":0.41 if spark else rng.randf_range(0.96,1.68)})

func _process(delta):
	var dt = minf(delta,0.064)
	for idx in range(fragments.size()-1,-1,-1):
		var f = fragments[idx]
		f.age += delta
		if f.age >= f.life:
			f.obj.queue_free()
			fragments.remove_at(idx)
			continue
		f.velocity.y -= 12.8*dt
		f.obj.position += f.velocity*dt
		f.obj.rotation += f.spin*dt
		if f.obj.position.y < f.floor and f.velocity.y < 0:
			f.obj.position.y = f.floor
			f.velocity.y *= -0.34
			f.velocity.x *= 0.52
			f.velocity.z *= 0.52
			f.spin *= 0.54
		if f.age > f.life-0.24:
			f.obj.scale *= exp(-dt*9.0)
