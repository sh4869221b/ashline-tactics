extends Node

const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Port = preload("res://view/world.gd")
var world
var title

func _ready():
	var b = Mission.new().start(Campaign.create())
	world = Port.new()
	add_child(world)
	world.setup(b)
	world.portrait()
	title = Label.new()
	title.text = "ASHLINE   /   灰潮線"
	title.add_theme_font_override("font", preload("res://art/HarborUI.ttf"))
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_x",2)
	title.add_theme_constant_override("shadow_offset_y",3)
	title.position = Vector2(92,350)
	add_child(title)
	var args = OS.get_cmdline_user_args()
	if "--smoke" in args:
		await get_tree().process_frame
		print("ASHLINE_SMOKE_OK")
		get_tree().quit()
	elif "--capture" in args:
		await _capture("portrait")
		title.hide()
		world.home()
		await _capture("district")
		world.target_zoom = 12.7
		world.target_yaw = 0.43
		world.target_focus = world.location(b.s.units[1].pos)-Vector3.BACK*3.0
		world.pitch = 0.74
		world.snap()
		await _capture("near")
		print("ASHLINE_CAPTURE_OK")
		get_tree().quit()

func _capture(tag):
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path = OS.get_environment("ASHLINE_SCREEN_DIR")
	if get_viewport().get_texture().get_image().save_png(path.path_join(tag+".png")) != OK:
		get_tree().quit(2)

func _unhandled_key_input(event):
	if event.pressed and event.keycode == KEY_ENTER:
		title.hide()
		world.home()
