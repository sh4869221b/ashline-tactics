extends Node

# Main owns the scene and session state; controllers own behavior.
const SaveManager = preload("res://session/save_manager.gd")
const CampaignFlow = preload("res://session/campaign_flow.gd")
const Aiming = preload("res://session/aiming.gd")
const TurnFlow = preload("res://session/turn_flow.gd")
const EventPresentation = preload("res://session/event_presentation.gd")
const DisplaySettings = preload("res://session/display_settings.gd")
const DesktopInput = preload("res://session/desktop_input.gd")
const Commands = preload("res://session/commands.gd")

const Navigation = preload("res://core/navigation.gd")
const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Data = preload("res://core/catalog.gd")
const Board = preload("res://core/board.gd")
const Book = preload("res://core/archive.gd")
const Port = preload("res://view/world.gd")
const Desk = preload("res://view/interface.gd")
const Effects = preload("res://view/effects.gd")
const Sound = preload("res://view/sound.gd")
var world
var assets = {}
var ui
var audio
var fx
var playback = preload("res://view/playback.gd").new()
const PROFILE_COUNT = 3
var profile_root = "user://campaign"
var profile_list = []
var pending_level = 1
var archive
var campaign = {}
var practice
var manual = preload("res://view/field_guide.gd").new()
var battle
var saved = {}
var page = "title"
var modal = ""
var slot = 0
var member = 0
var choice = 0
var showcase
var rotating_suit = false
var active = 0
var pad_index = 0
var echo_index = 0
var busy = false
var hovered = -1
var target = -1
var prediction = {}
var action = "move"
var aim = {}
var grid = true
var route_on = false
var course = {}
var log_open = false
var toast = ""
var toast_time = 0.0
var float_label = ""
var float_pos = -1
var float_color = Color.WHITE
var rewards = []
var dragging = false
var view_backup = {}
var prefs = {"volume":0.7,"score":true,"ambient":true,"shadows":true,"weather":true,"follow":true,"speed":0,"profile":0}
var testing = false
var closing = false
var hdr_status = "off"
var hdr_headroom = 1.0
var pad = preload("res://view/gamepad.gd").new()

func _ready():
	get_tree().auto_accept_quit = false
	Input.joy_connection_changed.connect(pad.disconnected)
	var args = OS.get_cmdline_user_args()
	testing = "--capture" in args or "--smoke" in args or "--rehearse" in args or "--verify-preview" in args or "--verify-renderer" in args
	if "--verify-preview" in args:
		profile_root = "user://qa-v010"
	elif testing:
		profile_root = "user://qa-"+str(OS.get_process_id())
	if not testing:
		_load_prefs()
	archive = _book(prefs.profile)
	audio = Sound.new()
	add_child(audio)
	audio.set_mix(prefs.volume,prefs.score,prefs.ambient)
	var layer = CanvasLayer.new()
	add_child(layer)
	ui = Desk.new()
	layer.add_child(ui)
	ui.install(self)
	get_window().min_size = Vector2i(1024,576)
	_title()
	_apply_upscaling()
	_apply_hdr()
	if "--verify-renderer" in args:
		await RenderingServer.frame_post_draw
		var actual = RenderingServer.get_current_rendering_method()
		var vp = get_viewport()
		print("ASHLINE_RENDERER ",actual," ",RenderingServer.get_current_rendering_driver_name(),
			" ",DisplayServer.get_name().to_lower()," ", vp.scaling_3d_mode," ",vp.scaling_3d_scale)
		print("ASHLINE_HDR_STATUS ",hdr_status," ",get_window().hdr_output_requested,
			" ",get_window().get_output_max_linear_value())
		exit_game()
		return
	if testing:
		await get_tree().process_frame
		await preload("res://tests/entry.gd").new().run(self,args)

func _apply_upscaling():
	return DisplaySettings._apply_upscaling(self)

func _apply_hdr():
	return DisplaySettings._apply_hdr(self)

func _hdr_range_changed(maximum):
	return DisplaySettings._hdr_range_changed(self,maximum)

func _apply_scene_tonemap():
	return DisplaySettings._apply_scene_tonemap(self)

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		exit_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# Mouse releases can arrive at a different window after switching away.
		dragging = false
		rotating_suit = false
		pad.reset_motion()

func exit_game(code = 0):
	if closing:
		return
	closing = true
	if not testing and not practice and not campaign.is_empty():
		# The model may already be settled while a final effect is visible.
		if page == "battle" and battle and battle.s.result == "win":
			Campaign.resolve(campaign,battle.s)
		_save()
	if audio and not audio.quiet:
		audio.shutdown()
		# A mixing callback must see the stopped streams before tree teardown.
		await get_tree().create_timer(0.16,true,false,true).timeout
	get_tree().quit(code)

func _load_prefs():
	return DisplaySettings._load_prefs(self)

func _store_prefs():
	return DisplaySettings._store_prefs(self)

func notify(message,seconds = 3.0):
	toast = message
	toast_time = seconds

func _save():
	return SaveManager._save(self)

func _build_world(model):
	var previous = world
	if previous:
		previous.visible = false
	world = Port.new()
	add_child(world)
	world.setup(model,assets,previous)
	_apply_scene_tonemap()
	if previous:
		previous.queue_free()
	world.sun.shadow_enabled = prefs.shadows
	world.atmosphere.visible = prefs.weather
	fx = Effects.new()
	fx.grain = assets.grain
	fx.deck = model.s.cells
	world.add_child(fx)

func _book(index):
	return SaveManager._book(self,index)

func _view_profiles():
	return SaveManager._view_profiles(self)

func _select_profile(index,copy_current):
	return SaveManager._select_profile(self,index,copy_current)

func _new_campaign(level):
	return SaveManager._new_campaign(self,level)

func _start_practice():
	return CampaignFlow._start_practice(self)

func _title():
	return CampaignFlow._title(self)

func _base(write_save = true):
	return CampaignFlow._base(self,write_save)

func _deploy(resume = {}):
	return CampaignFlow._deploy(self,resume)

func _result():
	return CampaignFlow._result(self)

func cancel_target():
	return Aiming.cancel_target(self)

func _clear():
	return Aiming._clear(self)

func _replot():
	return Aiming._replot(self)

func _select(id,recenter = true):
	return Aiming._select(self,id,recenter)

func _pick_member(id):
	return CampaignFlow._pick_member(self,id)

func _back():
	return Commands._back(self)

func choose(key):
	return Commands.choose(self,key)

func _choose_action(next):
	return Aiming._choose_action(self,next)

func _cycle_target(direction):
	return Aiming._cycle_target(self,direction)

func _find_cell(pos):
	return Aiming._find_cell(self,pos)

func _update_hover(pos):
	return Aiming._update_hover(self,pos)

func _hover_cell(current):
	return Aiming._hover_cell(self,current)

func _click_cell(k):
	return Aiming._click_cell(self,k)

func _execute(allow_friendly = false):
	return await TurnFlow._execute(self,allow_friendly)

func _enemy_phase():
	return await TurnFlow._enemy_phase(self)

func _play_events(list):
	return await EventPresentation._play_events(self,list)

func _word(label,pos,color,duration):
	return await EventPresentation._word(self,label,pos,color,duration)

func _process(delta):
	return DesktopInput._process(self,delta)

func _view_model(id):
	return DisplaySettings._view_model(self,id)

func _toggle_view():
	return DisplaySettings._toggle_view(self)

func _inspect(event):
	return DesktopInput._inspect(self,event)

func _input(event):
	return DesktopInput._input(self,event)

func _key(code):
	return DesktopInput._key(self,code)
