extends Node3D

const Board = preload("res://core/board.gd")
const Data = preload("res://core/catalog.gd")
const G = preload("res://view/geometry.gd")
const Beacon = preload("res://view/beacon.gd")
const Actor = preload("res://view/actor.gd")
const Layout = preload("res://view/port.gd")
const Props = preload("res://view/fixtures.gd")
const SURFACE = preload("res://view/weathered.gdshader")
const WATER = preload("res://view/tide.gdshader")
const Y = Vector3.UP
const STYLE = {
	"amber":["a4bccc","cbd7df","ffe1bb",-36,-34,1.61,0.52],
	"rain":["7394a7","b0cbd7","dcefff",-51,27,1.22,0.96],
	"night":["344862","88a6d6","acd5ff",-29,-61,0.91,0.84],
	"mist":["bdcdcf","dce0df","fff3d6",-46,46,1.36,0.82],
	"rust":["b6a294","c2bbba","ffc28a",-27,19,1.77,0.32],
	"dawn":["adb4cc","bbc8df","ffb988",-23,-44,1.69,0.70]
}
var battle
var cam
var env
var sun
var fixtures = {}
var hit_boxes = {}
var rigs = {}
var assets = {}
var prototypes = {}
var legacy_layout = []
var docks
var atmosphere
var flights
var layout_key = PackedInt32Array()
var markers = []
var payload
var actor_mat
var road_mat
var metal
var water
var focus = Vector3.ZERO
var target_focus = Vector3.ZERO
var yaw = 0.0
var target_yaw = 0.0
var zoom = 32.0
var target_zoom = 32.0
var pitch = 0.91
var mode = "battle"
var time = 0.0
var hero = 0
var quality = 1
var cover_cut = false
var wind = 0.0
var shadows = {}
var shadow_mat

func _contact(parent,scale_x,scale_z):
	if not shadow_mat:
		shadow_mat = ShaderMaterial.new()
		shadow_mat.shader = preload("res://view/contact.gdshader")
	var plane = PlaneMesh.new()
	plane.size = Vector2(scale_x,scale_z)
	var contact = MeshInstance3D.new()
	contact.mesh = plane
	contact.material_override = shadow_mat
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.position.y = 0.046
	parent.add_child(contact)
	return contact

func setup(model,library = {},previous = null):
	battle = model
	assets = library
	if not assets.has("rigs"):
		assets.rigs = {}
		assets.props = {}
	prototypes = assets.props
	var stage = battle.s.stage
	cam = Camera3D.new()
	cam.near = 0.08
	cam.far = 320.0
	add_child(cam)
	cam.current = true
	_environment(Data.OPS[stage].weather)
	# A briefing and its deployment use the same fixed terrain. Transfer
	# only the quay. Units, objectives and destructible cover stay separate.
	layout_key = Layout.signature(battle.s)
	if previous and previous.layout_key == layout_key:
		docks = previous.docks
		docks.reparent(self,false)
		previous.docks = null
	else:
		docks = Node3D.new()
		docks.name = "Quayside"
		add_child(docks)
		Layout.new().create(docks,battle.s,road_mat,metal,water)
	var climate = Data.OPS[stage].weather
	flights = preload("res://view/steps.gd").new()
	flights.name = "Quay stairs"
	flights.material_override = metal
	add_child(flights)
	atmosphere = preload("res://view/weather.gd").new()
	add_child(atmosphere)
	atmosphere.build(battle.s,climate,assets,Color(STYLE[climate][0]))
	for k in Board.SIZE:
		_fixture(k)
	for u in battle.s.units:
		_actor(u)
	_objectives()
	home()
	sync()
	return self

func _surface_noise():
	var noise = FastNoiseLite.new()
	noise.seed = 8841
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.027
	noise.fractal_octaves = 6
	var tile = noise.get_seamless_image(256,256,false,false,0.16,true)
	tile.generate_mipmaps()
	return ImageTexture.create_from_image(tile)

func _environment(weather):
	var style = STYLE[weather]
	var world = WorldEnvironment.new()
	env = Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(style[0])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(style[1])
	env.ambient_light_energy = 0.54 if weather != "night" else 0.61
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.91
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(style[0])
	env.fog_light_energy = 0.99
	env.fog_density = 0.79
	env.fog_depth_begin = 32.0
	env.fog_depth_end = 101.0 if weather != "mist" else 83.0
	env.fog_depth_curve = 1.7
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.01
	env.adjustment_saturation = 1.03
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.name = "Quay light"
	sun.light_color = Color(style[2])
	sun.light_energy = style[5] * 0.73
	sun.rotation_degrees = Vector3(style[3],style[4],0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 1.05
	sun.shadow_opacity = 0.88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 91.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.light_color = Color("a4d6f9")
	fill.light_energy = 0.20
	fill.rotation_degrees = Vector3(-24,135,0)
	add_child(fill)
	if not assets.has("grain"):
		assets.grain = _surface_noise()
	var grain = assets.grain
	metal = ShaderMaterial.new()
	metal.shader = SURFACE
	metal.set_shader_parameter("grit",grain)
	metal.set_shader_parameter("rain",style[6])
	metal.set_shader_parameter("sky_color",Color(style[0]))
	road_mat = metal.duplicate()
	road_mat.set_shader_parameter("paving",true)
	actor_mat = metal.duplicate()
	actor_mat.set_shader_parameter("tailored",true)
	water = ShaderMaterial.new()
	water.shader = WATER
	water.set_shader_parameter("swell",grain)
	water.set_shader_parameter("horizon",Color(style[0]))
	water.set_shader_parameter("warmth",0.045 if weather=="night" else (0.86 if weather in ["amber","dawn","rust"] else 0.22))
	if weather == "night":
		for k in [Board.at(2,9),Board.at(13,7),Board.at(8,12)]:
			var lamp = OmniLight3D.new()
			lamp.position = location(k)+Y*3.9
			lamp.light_color = Color("ffad69")
			lamp.omni_range = 10.4
			lamp.light_energy = 5.2
			add_child(lamp)

func location(cell):
	return Board.world(battle.s.cells,cell)

func _remnant(cell,k):
	if cell.kind!="rubble":
		return ""
	if cell.has("former"):
		return cell.former
	# v0.1.0 saved a broken tile without its original material. Rebuild its
	# appearance from the district plan without editing the player's save.
	if legacy_layout.is_empty():
		legacy_layout = Board.new().generate(battle.s.stage).cells
	return legacy_layout[k].kind

func _fixture(k):
	var cell = battle.s.cells[k]
	if cell.kind in ["floor","pool"]:
		return
	if fixtures.has(k):
		fixtures[k].queue_free()
	var style = (k*31+battle.s.stage*17+int(k/Board.W)*3)%4
	var join_end = cell.get("join_end",0)
	var former = _remnant(cell,k)
	var key = cell.kind+str(style)+str(join_end)+former
	if not prototypes.has(key):
		prototypes[key] = Props.make(cell.kind,style,null,join_end,former)
	var obj = MeshInstance3D.new()
	obj.mesh = prototypes[key]
	obj.material_override = metal
	obj.position = location(k)
	obj.rotation.y = cell.axis*PI*0.5
	obj.name = cell.kind+str(k)
	add_child(obj)
	fixtures[k] = obj
	var size = Vector2(3.05,2.59)
	if cell.kind == "wall" or cell.kind == "barrier":
		size = Vector2(3.13,1.89)
	if cell.kind == "rubble":
		size = Vector2(2.52,2.38)
	shadows[k] = _contact(obj,size.x,size.y)

func _actor(unit):
	var rig = Actor.new().setup(unit,actor_mat,assets.rigs)
	rig.position = location(unit.pos)
	add_child(rig)
	rigs[unit.id] = rig
	_contact(rig,1.32 if unit.team == 0 else 2.42,1.24 if unit.team == 0 else 2.42)

func _objectives():
	var state = battle.s
	for i in state.sites.size():
		var device = Beacon.new()
		add_child(device)
		device.build(state.mode,i,metal)
		device.position = location(state.sites[i])
		markers.append(device)

func _transport():
	var carrier = battle.s.carrier
	if carrier < 0:
		if payload:
			payload.queue_free()
			payload = null
		return
	var back = rigs[carrier].torso
	if not payload:
		payload = Beacon.capsule(actor_mat)
		back.add_child(payload)
	elif payload.get_parent()!=back:
		payload.reparent(back,false)
	payload.position = Vector3(0,0.178,0.357)
	payload.scale = Vector3.ONE*0.91

func sync():
	var s = battle.s
	atmosphere.sync(s)
	flights.sync(s)
	for k in fixtures:
		if s.cells[k].kind == "rubble" and not fixtures[k].name.begins_with("rubble"):
			_fixture(k)
	for u in s.units:
		if not rigs.has(u.id):
			_actor(u)
		var a = rigs[u.id]
		a.position = location(u.pos)
		a.disabled = u.hp <= 0
		a.guarded = battle.protected_core(u)
		a.charging = u.has("echo") and u.mark == 0
		a.visible = true
		a.at_cover = false
		for k in Board.adjacent(u.pos):
			if Board.strength(s.cells[k]) > 0:
				a.at_cover = true
		a.motion = 0.0
	for i in markers.size():
		markers[i].position = location(s.sites[i])
		markers[i].set_status(i in s.done,s.carrier>=0)
	_transport()
	_apply_cut()

func _apply_cut():
	hit_boxes.clear()
	for k in fixtures:
		var cell = battle.s.cells[k]
		fixtures[k].scale.y = 0.27 if cover_cut and Board.strength(cell) == 2 else 1.0
		if Board.strength(cell) > 0:
			hit_boxes[k] = fixtures[k].transform * fixtures[k].get_aabb()

func set_cut(on):
	cover_cut = on
	_apply_cut()

func home():
	mode = "battle"
	target_focus = Vector3(0,0.0,3.16)
	target_yaw = deg_to_rad(18.0)
	target_zoom = 34.1
	pitch = deg_to_rad(53.5)
	cam.fov = 31.0
	cam.near = 0.25
	for unit in battle.s.units:
		var actor = rigs[unit.id]
		actor.facing = (0.12*(unit.id%4-1.5) if unit.team == 0 else PI+0.32*sin(unit.id*4.37))
		actor.visible = true
	snap()

func portrait(id = 0):
	mode = "portrait"
	hero = id
	cam.fov = 32.0
	cam.near = 0.057
	time = 0.0
	for k in rigs:
		rigs[k].visible = k == id or rigs[k].team == 1
	rigs[id].facing = PI-0.23
	rigs[id].rotation.y = rigs[id].facing
	rigs[id].at_cover = false
	rigs[id].on_display = true
	rigs[id]._animate(0.0)
	var rim = OmniLight3D.new()
	rim.position = rigs[id].position+Vector3(1.15,2.32,-1.21)
	rim.light_color = Color("ffcb91")
	rim.omni_range = 4.7
	rim.light_energy = 6.2
	add_child(rim)
	var key = OmniLight3D.new()
	key.position = rigs[id].position+Vector3(-1.22,2.14,1.52)
	key.light_color = Color("c6e7f0")
	key.omni_range = 4.0
	key.light_energy = 3.1
	add_child(key)
	_update_camera()

func snap():
	focus = target_focus
	yaw = target_yaw
	zoom = target_zoom
	_update_camera()

func turn(direction):
	target_yaw += deg_to_rad(45.0)*direction

func dolly(amount):
	target_zoom = clampf(target_zoom+amount,7.6,46.0)

func pan(axes):
	var right = Vector3(cos(yaw),0,-sin(yaw))
	var back = Vector3(sin(yaw),0,cos(yaw))
	target_focus += (axes.x*right+axes.y*back)*zoom*0.033
	target_focus.x = clampf(target_focus.x,-18,18)
	target_focus.z = clampf(target_focus.z,-16,16)

func center_on(k):
	target_focus = location(k)

func _update_camera():
	if mode == "portrait":
		var pos = rigs[hero].position
		var dir = Vector3(0.45+0.08*sin(time*0.12),0,1.0).normalized()
		var right = Vector3(dir.z,0,-dir.x)
		var aim = pos + Y*1.275 - right*0.574
		cam.position = aim + dir*2.52+Y*(0.14+0.045*sin(time*0.35))
		cam.look_at(aim,Y)
		env.fog_depth_begin = 3.4
		env.fog_depth_end = 32.0
		env.fog_depth_curve = 0.95
	else:
		var dist = zoom*0.5/tan(deg_to_rad(cam.fov)*0.5)
		var dir = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
		cam.position = focus+dir*dist
		cam.look_at(focus,Y)
		env.fog_depth_begin = maxf(4.0,dist-13.0)
		env.fog_depth_end = dist + 57.0
		env.fog_depth_curve = 2.2

func screen(k,h = 0.0):
	return cam.unproject_position(location(k)+Y*h)

func pick(mouse,prefer_units = true,include_down = false):
	var closest = -1
	var distance = INF
	if prefer_units:
		for u in battle.s.units:
			if u.hp <= 0 and not (include_down and u.team == 0):
				continue
			var feet = screen(u.pos)
			var head = screen(u.pos,1.71)
			var d = mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse,feet,head))
			var limit = maxf(12.0,feet.distance_to(head)*0.43)
			if d < limit and d < distance:
				closest = u.pos
				distance = d
		if closest >= 0:
			return closest
	var origin = cam.project_ray_origin(mouse)
	var direction = cam.project_ray_normal(mouse)
	# The top of a wall projects over a different ground tile. Pick its
	# current 3D bounds first, including the lowered cutaway state.
	var nearest = INF
	for key in hit_boxes:
		var hit = hit_boxes[key].intersects_ray(origin,direction)
		if hit == null: continue
		var depth = origin.distance_squared_to(hit)
		if depth < nearest:
			nearest = depth
			closest = key
	for level in [2,1,0]:
		var t = (level*Board.STEP-origin.y)/direction.y
		var p = origin + t*direction
		var x = floori(p.x/Board.TILE + Board.W*0.5)
		var z = floori(p.z/Board.TILE + Board.D*0.5)
		var k = Board.at(x,z)
		if k >= 0 and battle.s.cells[k].level == level:
			return closest if nearest < t*t else k
	return closest

func _process(delta):
	time += delta
	var t = 1.0-exp(-minf(0.15,delta)*10.4)
	focus = focus.lerp(target_focus,t)
	zoom = lerpf(zoom,target_zoom,t)
	yaw = lerp_angle(yaw,target_yaw,t)
	_update_camera()
