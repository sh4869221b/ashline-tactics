extends SubViewport

# A separate studio keeps the live roster, hidden harbour and all gameplay
# transforms untouched. Only the meshes are shared with the mission.
const Actor = preload("res://view/actor.gd")
var model
var material
var aim = PI-0.41

func setup(app):
	transparent_bg = true
	size = Vector2i(534,708)
	msaa_3d = Viewport.MSAA_2X
	world_3d = World3D.new()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var studio = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0a161b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c7dce5")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.12
	e.tonemap_white = 3.3
	studio.environment = e
	add_child(studio)
	var lens = Camera3D.new()
	add_child(lens)
	lens.position = Vector3(0,1.41,3.04)
	lens.fov = 24.8
	lens.look_at(Vector3(0,1.221,0),Vector3.UP)
	lens.current = true
	_light(Vector3(-1.13,1.65,1.66),"ffebce",1.32)
	_light(Vector3(1.33,0.37,1.35),"d0e7fa",0.63)
	_light(Vector3(1.00,0.75,-1.63),"91dfff",2.65)
	material = app.world.actor_mat.duplicate()
	material.set_shader_parameter("sky_color",Color("8cbcdc"))
	material.set_shader_parameter("rain",0.11)
	display(app)

func _light(from,rgb,energy):
	var lamp = DirectionalLight3D.new()
	add_child(lamp)
	lamp.position = from
	lamp.look_at(Vector3.ZERO,Vector3.UP)
	lamp.light_color = Color(rgb)
	lamp.light_energy = energy

func display(app):
	var m = app.campaign.roster[app.member]
	if model:
		model.visible = false
		model.queue_free()
	var unit = {"id":m.id,"team":0,"member":m.id,"perks":m.perks,"role":m.role,"hp":1}
	model = Actor.new().setup(unit,material,app.assets.rigs)
	add_child(model)
	model.on_display = true
	model.facing = aim
	model.rotation.y = aim
	model._animate(0)

func spin(radians,immediate = false):
	aim = wrapf(aim+radians,-PI,PI)
	model.facing = aim
	if immediate:
		model.rotation.y = aim
