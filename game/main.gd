extends Node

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
	var preset = OS.get_environment("ASHLINE_FSR2").strip_edges()
	if preset in ["","off"]:
		return
	var scales = {"quality":0.667,"balanced":0.588,"performance":0.5}
	if not scales.has(preset):
		notify("FSR2：プリセット名が不明です。無効で起動しました。",6.0)
		return
	if RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":
		notify("FSR2：Vulkanを利用できないため無効です。",6.0)
		return
	var vp = get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = scales[preset]
	notify("FSR2：" + {"quality":"画質","balanced":"バランス","performance":"性能"}[preset],6.0)

func _apply_hdr():
	if OS.get_environment("ASHLINE_HDR")!="1":
		return
	if DisplayServer.get_name().to_lower()!="wayland" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":
		hdr_status = "blocked"
		notify("HDR：ネイティブ Wayland と Vulkan が必要です。SDR で表示します。",7.0)
		return
	var window = get_window()
	hdr_status = "requested"
	window.output_max_linear_value_changed.connect(_hdr_range_changed)
	window.hdr_output_requested = true
	if not window.hdr_output_requested:
		hdr_status = "fallback"
		notify("HDR：画面がHDR出力を受け付けないためSDRで表示します。",7.0)
		return
	_hdr_range_changed(window.get_output_max_linear_value())
	if hdr_status=="requested":
		notify("HDR を要求しました。表示機器の HDR 出力は未確認です。",7.0)

func _hdr_range_changed(maximum):
	var previous = hdr_status
	hdr_headroom = maximum
	hdr_status = "headroom" if maximum>1.001 else "requested"
	_apply_scene_tonemap()
	if hdr_status!=previous:
		notify("HDR 出力を確認しました。" if hdr_status=="headroom" else "HDR 出力範囲を確認できません。",7.0)

func _apply_scene_tonemap():
	if world and world.env:
		world.env.tonemap_mode = Environment.TONE_MAPPER_AGX if hdr_headroom>1.001 else Environment.TONE_MAPPER_ACES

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
	var config = ConfigFile.new()
	if FileAccess.file_exists("user://settings.cfg") and config.load("user://settings.cfg") == OK:
		for k in prefs:
			var v = config.get_value("play",k,prefs[k])
			if typeof(v) == typeof(prefs[k]):
				prefs[k] = v
	prefs.speed = clampi(prefs.speed,0,2)
	prefs.profile = clampi(prefs.profile,0,PROFILE_COUNT-1)
	prefs.volume = clampf(prefs.volume,0,1)

func _store_prefs():
	audio.set_mix(prefs.volume,prefs.score,prefs.ambient)
	if world:
		world.sun.shadow_enabled = prefs.shadows
		world.atmosphere.visible = prefs.weather
	if testing:
		return
	var config = ConfigFile.new()
	for k in prefs:
		config.set_value("play",k,prefs[k])
	if config.save("user://settings.cfg") != OK:
		notify("設定を保存できません")

func notify(message,seconds = 3.0):
	toast = message
	toast_time = seconds

func _save():
	if practice:
		return true
	if campaign.is_empty():
		return false
	var state = battle.s if page == "battle" and battle and battle.s.result != "win" else {}
	if not archive.save(campaign,state):
		notify(archive.notice,7.0)
		return false
	return true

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

# Slot 01 keeps the first release's filename. Test profiles always use
# their own prefix, also when going through the slot chooser.
func _book(index):
	return Book.new(profile_root+("" if index==0 else "-%d" % (index+1)))

func _view_profiles():
	profile_list.clear()
	for i in PROFILE_COUNT:
		var book = _book(i)
		var data = book.read_save()
		var entry = {"present":book.present(),"valid":not data.is_empty(),"notice":book.notice}
		if entry.valid:
			var c = data.campaign
			var members = []
			for id in c.squad:
				var m = c.roster[id]
				members.append("%s %d" % [m.name,m.perks.size()])
			entry.stage = c.stage
			entry.sorties = c.sorties
			entry.level = c.difficulty
			entry.completed = c.completed
			entry.turn = data.battle.get("round",0)
			entry.team = "　".join(members)
		profile_list.append(entry)
	modal = "profiles"

func _select_profile(index,copy_current):
	if index<0 or index>=PROFILE_COUNT or page!="title" or modal!="profiles":
		return
	var dest = _book(index)
	if copy_current:
		var source = archive.read_save()
		# Include partial and recoverable records even if the dialog was
		# opened before a file was created.
		if dest.present() or source.is_empty():
			_view_profiles()
			notify("空きの記録を選んでください")
			return
		if not dest.save(source.campaign,source.battle):
			notify(dest.notice,6.0)
			return
	archive = dest
	prefs.profile = index
	_store_prefs()
	saved = archive.read_save()
	modal = ""
	if archive.notice:
		notify(archive.notice,8.0)
	elif copy_current:
		notify("記録 %02d に複製しました。この記録で再開します。" % (index+1))
	else:
		notify("記録 %02d を選択しました" % (index+1))

func _new_campaign(level):
	if page!="title" or level not in [0,1,2]:
		return
	var fresh = Campaign.create(9137 if testing else randi_range(100,1000000),level)
	# Remain on the title if the first save fails. Preserve the previous
	# campaign as a backup until the player's next change.
	if not archive.save(fresh):
		notify(archive.notice,7.0)
		modal = ""
		return
	slot = 0
	campaign = fresh
	_base(false)

func _start_practice():
	practice = preload("res://view/practice.gd").new()
	campaign = Campaign.create()
	slot = 0
	toast_time = 0.0
	_deploy()

func _title():
	practice = null
	page = "title"
	modal = ""
	busy = false
	battle = null
	campaign = {}
	saved = archive.read_save()
	var example = Mission.new().start(Campaign.create())
	_build_world(example)
	world.portrait()
	if archive.notice:
		notify(archive.notice,8.0)

func _base(write_save = true):
	page = "base"
	modal = ""
	battle = null
	busy = false
	member = campaign.squad[slot]
	if world.mode == "portrait" or world.battle.s.stage != campaign.stage:
		_build_world(Mission.new().start(campaign))
	world.home()
	world.target_zoom = 25
	world.target_yaw = -0.42
	world.snap()
	if write_save:
		_save()

func _deploy(resume = {}):
	page = "battle"
	modal = ""
	busy = false
	battle = Mission.new().start(campaign) if resume.is_empty() else Mission.new().restore(resume)
	_build_world(battle)
	active = maxi(0,battle.next_ready())
	pad_index = 0
	echo_index = 0
	log_open = false
	route_on = false
	course = {}
	grid = true
	dragging = false
	_clear()
	float_label = ""
	_save()
	if battle.s.result:
		_result()
	elif battle.s.phase == 1:
		_enemy_phase()
	else:
		audio.cue("enter")
		if not practice: notify(Data.OPS[battle.s.stage].order,3.6)

func _result():
	if practice:
		busy = false
		modal = "drill_over"
		audio.cue("win" if battle.s.result=="win" else "loss")
		return
	page = "result"
	busy = false
	_clear()
	if battle.s.result == "win":
		rewards = Campaign.resolve(campaign,battle.s)
		audio.cue("win")
	else:
		rewards = []
		audio.cue("loss")
	_save()

func cancel_target():
	if practice and practice.checking(self):
		practice.advance(self)
	_clear()

func _clear():
	aim = {}
	action = "move"
	target = -1
	hovered = -1
	prediction = {}

func _replot():
	course = Navigation.plan(battle,active) if route_on and page=="battle" and not busy else {}

func _select(id,recenter = true):
	if busy or id < 0 or id >= 4 or battle.s.units[id].hp <= 0:
		return
	if recenter or world.zoom < 21.0:
		world.center_on(battle.s.units[id].pos)
	active = id
	_clear()
	_replot()
	audio.cue("pick")

func _pick_member(id):
	if id<0 or id>=campaign.roster.size():
		return
	member = id
	var position = campaign.squad.find(member)
	if position>=0:
		slot = position
	if showcase:
		showcase.display(self)

func _back():
	rotating_suit = false
	if practice and modal in ["trained","drill_over"]:
		_title()
		return
	if modal=="promote" and showcase:
		modal = "growth"
		return
	if showcase:
		showcase.queue_free()
		showcase = null
	modal = ""

func choose(key):
	if not key:
		return
	audio.cue("click")
	if (key=="drill" and page=="title") or (key=="practice_restart" and practice):
		_start_practice()
		return
	if practice:
		match key:
			"practice_hint":
				practice.preview(self)
				return
			"drill_exit":
				_title()
				return
			"practice_free":
				if modal=="trained":
					modal = ""
					practice.free_play = true
					_clear()
				return
			"end":
				if not practice.end_allowed():
					notify("基本演習の手順を確認してください。H で指示を選択できます。")
					return
	if modal=="guide":
		if key.begins_with("manual_"):
			manual.input(key)
			return
		if key=="lookup_member" and page=="base":
			modal = ""
			choose("growth")
			return
	if key == "close":
		_back()
		return
	if key == "confirm":
		var was = modal
		modal = ""
		match was:
			"end": _enemy_phase()
			"leave":
				if _save(): _title()
			"quit": exit_game()
			"replace": _new_campaign(pending_level)
			"repeat","deploy": _deploy()
			"charge": _execute(true)
			"promote":
				if Campaign.promote(campaign,member,choice):
					if _save():
						notify(campaign.roster[member].name+"　昇進しました")
						audio.cue("win")
						if showcase: showcase.display(self)
					else:
						campaign.roster[member].perks.pop_back()
				if showcase:
					modal = "growth"
		return
	if page=="title":
		if key=="profiles":
			_view_profiles()
			return
		if key.begins_with("record_") or key.begins_with("copy_"):
			_select_profile(key.get_slice("_",1).to_int(),key.begins_with("copy_"))
			return
	if key in ["guide","settings","pause","new","quit","leave","repeat"]:
		modal = key
		return
	if key in ["score","ambient","vol_down","vol_up","speed","shadows","weather","follow","window"]:
		match key:
			"ambient": prefs.ambient = not prefs.ambient
			"score": prefs.score = not prefs.score
			"vol_down": prefs.volume = maxf(0.0,prefs.volume-0.1)
			"vol_up": prefs.volume = minf(1.0,prefs.volume+0.1)
			"speed": prefs.speed = (prefs.speed+1)%3
			"shadows": prefs.shadows = not prefs.shadows
			"weather": prefs.weather = not prefs.weather
			"follow": prefs.follow = not prefs.follow
			"window":
				var current = DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if current == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_store_prefs()
		return
	if key.begins_with("difficulty_"):
		if page!="title" or modal!="new": return
		pending_level = key.get_slice("_",1).to_int()
		if archive.present():
			modal = "replace"
		else:
			_new_campaign(pending_level)
	elif key == "resume":
		saved = archive.read_save()
		if not saved.is_empty():
			campaign = saved.campaign
			slot = 0
			if saved.battle.is_empty():
				_base()
			else:
				_deploy(saved.battle)
	elif key == "home":
		if _save():
			_title()
	elif key == "base":
		_base()
	elif key == "swap":
		if Campaign.switch_member(campaign,slot,member):
			_save()
	elif key.begins_with("person_"):
		_pick_member(key.get_slice("_",1).to_int())
	elif key=="growth" and page=="base" and not modal:
		showcase = preload("res://view/showcase.gd").new()
		add_child(showcase)
		showcase.setup(self)
		modal = "growth"
	elif key in ["next_member","prev_member"] and modal=="growth":
		_pick_member(posmod(member+(1 if key=="next_member" else -1),campaign.roster.size()))
	elif key in ["spin_left","spin_right"] and modal=="growth":
		showcase.spin(PI/4 if key=="spin_left" else -PI/4)
	elif key.begins_with("promote_") and page=="base" and modal in ["","growth"]:
		if not Data.ready_for_promotion(campaign.roster[member]):
			return
		choice = key.get_slice("_",1).to_int()
		modal = "promote"
	elif key in ["prev_op","next_op"] and campaign.completed:
		campaign.stage = posmod(campaign.stage+(1 if key=="next_op" else -1),Data.OPS.size())
		_base()
	elif key == "deploy":
		for id in campaign.squad:
			if Data.ready_for_promotion(campaign.roster[id]):
				modal = "deploy"
				return
		_deploy()
	elif key == "retry":
		_deploy()
	elif page == "battle" and not busy:
		if key.begins_with("unit_"):
			var n = key.get_slice("_",1).to_int()
			_select(n,n==active)
		elif key in ["aim_prev","aim_next"]:
			_cycle_target(1 if key=="aim_next" else -1)
		elif key.begins_with("act_"):
			_choose_action(key.get_slice("_",1))
		elif key == "echo":
			var sources = battle.echo_sources()
			if not sources.is_empty():
				var source = sources[echo_index%sources.size()]
				world.center_on(source.echo)
				world.target_zoom = minf(world.target_zoom,21.0)
				echo_index += 1
				notify("反響波　　範囲外へ移動、全遮蔽、防御、または発生源に共鳴タグ",3.7)
		elif key == "incoming":
			var pads = battle.incoming()
			if not pads.is_empty():
				var pad = pads[pad_index%pads.size()]
				world.center_on(pad.pos)
				world.target_zoom = minf(world.target_zoom,23.0)
				pad_index += 1
				notify("次の増援　" + Data.FOES[pad.role].name + "　／　入口を占めると阻止",2.5)
		elif key == "route":
			route_on = not route_on
			_replot()
			if route_on:
				if course.is_empty():
					notify("目標までの通路なし。破砕できる遮蔽を確認してください")
				else:
					notify("青線は目標までの経路。実線は最初の移動、点線はその先です。",3.4)
		elif key == "inspect":
			_toggle_view()
		elif key == "cut":
			world.set_cut(not world.cover_cut)
		elif key == "execute":
			_execute()
		elif key == "end":
			if battle.next_ready() >= 0:
				modal = "end"
			else:
				_enemy_phase()

func _choose_action(next):
	var why = battle.available(active,next)
	if why:
		notify(why)
		return
	_clear()
	action = next
	aim = battle.aim_choices(active,action)
	var unit = battle.s.units[active]
	if action in ["brace","watch","interact"] or (action == "skill" and unit.role == 1):
		prediction = battle.forecast(active,action,unit.pos)
		target = prediction.pos
	else:
		_update_hover(ui.mouse)

func _cycle_target(direction):
	if aim.is_empty() or busy or modal or page!="battle": return
	var slot = aim.keys().find(prediction.get("target",-1)) if target>=0 else -1
	var at = posmod(slot+direction,aim.size()) if slot>=0 else (0 if direction>0 else aim.size()-1)
	var pick = aim.values()[at]
	target = pick.pos
	hovered = target
	prediction = pick
	audio.cue("pick")
	if prefs.follow:
		var points = []
		for k in [battle.s.units[active].pos,target]:
			var foot = world.location(k)
			points.append(foot)
			points.append(foot+Vector3.UP*2.9)
		var plan = playback.framing(points,world.target_focus,world.target_zoom,
			world.target_yaw,world.pitch,world.cam.fov,ui.size.x/maxf(1.0,ui.size.y))
		if not plan.is_empty():
			world.target_zoom = plan.zoom
			world.target_focus = plan.focus

func _find_cell(pos):
	var role = battle.s.units[active].role
	if action == "charge":
		return world.pick(pos,false)
	for id in aim:
		if ui.card_rects.has(id) and ui.card_rects[id].has_point(pos):
			return aim[id].pos
	var tile = world.pick(pos,true,action == "skill" and role == 2)
	var walking = action == "move" or (action == "skill" and role == 0)
	# A bar can project directly over the next row. Never let its invisible
	# hit area capture a reachable destination or a visible actor underneath.
	if tile >= 0:
		if battle.occupant(tile) >= 0:
			return tile
		if walking and battle.routes(active,action).cost.has(tile):
			return tile
	for id in ui.card_rects:
		if ui.card_rects[id].has_point(pos) and (not walking or id >= 4):
			return battle.s.units[id].pos
	return tile

func _update_hover(pos):
	if page != "battle" or busy or modal or target >= 0:
		return
	var current = -1 if ui.blocked(pos) else _find_cell(pos)
	_hover_cell(current)

func _hover_cell(current):
	if hovered == current and not prediction.is_empty():
		return
	hovered = current
	if hovered < 0:
		prediction = {}
		return
	var id = battle.occupant(hovered)
	if id >= 4 and action == "move":
		prediction = battle.forecast(active,"pulse",hovered)
	else:
		prediction = battle.forecast(active,action,hovered)

func _click_cell(k):
	if k < 0 or busy or modal or page != "battle":
		return
	if target == k:
		_execute()
		return
	var id = battle.occupant(k)
	var unit = battle.s.units[active]
	if id >= 0 and id < 4 and action != "charge" and not (action=="skill" and unit.role == 2):
		_select(id,id==active)
		return
	if action in ["watch","brace","interact"] or (action == "skill" and unit.role==1):
		notify("Enter で実行、右クリックで取消")
		return
	if id >= 4 and action=="move":
		action = "pulse"
		aim = battle.aim_choices(active,action)
	var p = battle.forecast(active,action,k)
	prediction = p
	hovered = k
	target = k if p.legal else -1
	if p.legal:
		audio.cue("pick")
	else:
		audio.cue("back")
		notify(p.reason,1.9)

func _execute(allow_friendly = false):
	if target < 0 or busy or modal or page != "battle":
		return
	if practice and not practice.free_play:
		if practice.checking(self):
			cancel_target()
			return
		if not practice.ready(self):
			notify("演習の水色の印を確認。H で指示を選択できます。")
			return
	var p = battle.preview(active,action,target)
	if not p.legal:
		notify(p.reason)
		_clear()
		return
	if p.get("friendly",false) and not allow_friendly:
		modal = "charge"
		return
	playback.begin(world,prefs)
	playback.remember(battle)
	if not battle.act(active,action,target):
		playback.finish(world)
		notify("その行動は実行できません")
		return
	busy = true
	_clear()
	if battle.s.result == "":
		_save()
	await _play_events(battle.events)
	world.sync()
	playback.finish(world)
	busy = false
	if battle.s.result:
		_result()
		return
	if practice: practice.advance(self)
	_replot()
	if battle.s.units[active].ap <= 0:
		var id = battle.next_ready(active)
		if id >= 0:
			_select(id,false)
		else:
			await _enemy_phase()
	_update_hover(ui.mouse)

func _enemy_phase():
	if page != "battle" or busy or battle.s.result:
		return
	busy = true
	_clear()
	if battle.s.phase == 0:
		battle.end_turn()
	_save()
	audio.cue("enemy")
	playback.begin(world,prefs)
	while battle.s.phase == 1 and battle.s.result == "":
		playback.remember(battle)
		battle.enemy_step()
		await _play_events(battle.events)
		world.sync()
	playback.finish(world)
	busy = false
	if battle.s.result:
		_result()
	else:
		active = maxi(0,battle.next_ready())
		_replot()
		pad_index = 0
		echo_index = 0
		audio.cue("ready")
		_save()
		if practice and not practice.free_play:
			practice.advance(self)
		else:
			notify("第 %d ターン　自軍フェーズ" % battle.s.round,1.5)
		_update_hover(ui.mouse)

func _play_events(list):
	var pace = [1.0,0.47,0.0][prefs.speed]
	if pace == 0.0 or playback.skipped:
		return
	if ui.visible and playback.frame(world,list,ui.size):
		playback.headline = ""
		await get_tree().create_timer(0.236+0.081*pace).timeout
	for event in list:
		if playback.skipped: return
		playback.cue(event,battle)
		var rig = world.rigs.get(event.id)
		var tint = Desk.MINT if event.id < 4 else Desk.RED
		var dest = world.location(event.pos) if event.has("pos") else Vector3.ZERO
		match event.type:
			"move":
				var points = [world.location(event.start)]
				var ground = [battle.s.cells[event.start].kind]
				for cell in event.path:
					points.append(world.location(cell))
					ground.append(battle.s.cells[cell].kind)
				var path = preload("res://view/travel.gd").new()
				path.build(points,event.silent,rig.team==1,rig.rotation.y,ground)
				var tween = create_tween()
				playback.motion_tween = tween
				tween.tween_method(rig.advance.bind(path,audio),0.0,path.seconds,path.seconds*pace)
				await tween.finished
				playback.motion_tween = null
				rig.finish_step()
			"fire":
				rig.look_at_world(dest)
				rig.windup = 1.0
				await get_tree().create_timer(0.12*pace).timeout
				audio.cue_at("fire",world.cam,rig.position)
				var impact = dest+Vector3.UP*(1.02 if event.hit else 2.6)
				fx.ray(rig.position+Vector3.UP*1.24,impact,tint,0.16*pace)
				if not event.hit:
					await _word("回避",event.pos,Desk.WHITE,0.32*pace)
				else:
					await get_tree().create_timer(0.12*pace).timeout
			"burst":
				rig.look_at_world(dest)
				rig.windup = 1.0
				fx.lob(rig.position+Vector3.UP*1.34,dest+Vector3.UP*0.6,Desk.GOLD,0.475*pace)
				await get_tree().create_timer(0.476*pace).timeout
				audio.cue_at("burst",world.cam,dest)
				fx.flash(dest+Vector3.UP*1.65,Desk.GOLD,8.7,0.51*pace,7.0)
				fx.ripple(dest,Desk.GOLD,3.45,0.33*pace)
				for k in event.broken:
					world._fixture(k)
					fx.shatter(world.location(k),dest,battle.s.cells[k].former,pace)
				if event.broken.is_empty():
					fx.shatter(dest,dest,"",pace)
				await get_tree().create_timer(0.28*pace).timeout
			"hurt":
				rig.impact = 1.0
				rig.disabled = event.down
				audio.cue_at("hit",world.cam,dest)
				var label = "−%d" % event.amount
				if event.down: label += "　停止"
				if event.shield and not event.amount: label = "障壁"
				await _word(label,event.pos,Desk.RED if event.amount else Desk.MINT,0.36*pace)
			"support":
				audio.cue_at("support",world.cam,dest)
				fx.ripple(dest,Desk.MINT,2.41,0.39*pace)
				fx.flash(dest+Vector3.UP*1.05,Desk.MINT,3.65,0.54*pace)
				await _word(event.label,event.pos,Desk.MINT,0.39*pace)
			"telegraph":
				audio.cue_at("echo",world.cam,dest)
				fx.ripple(dest,Desk.WAVE,2.45,0.46*pace)
				await _word(event.label,event.pos,Desk.WAVE,0.42*pace)
			"echo":
				if event.muted:
					await _word("反響波を解除",event.pos,Desk.MINT,0.43*pace)
				else:
					audio.cue_at("echo",world.cam,dest)
					fx.flash(dest+Vector3.UP,Desk.WAVE,4.8,0.47*pace,2.35)
					fx.ripple(dest,Desk.WAVE,event.radius,0.42*pace)
					await _word("反響波",event.pos,Desk.WAVE,0.41*pace)
			"arrival":
				if not world.rigs.has(event.id):
					world._actor(battle.s.units[event.id])
				fx.ripple(dest,Desk.RED,1.42,0.36*pace)
				await _word(event.label,event.pos,tint,0.46*pace)
			"stance":
				await _word(event.label,event.pos,tint,0.24*pace)

func _word(label,pos,color,duration):
	float_label = label
	float_pos = pos
	float_color = color
	await get_tree().create_timer(duration).timeout
	float_label = ""

func _process(delta):
	if closing:
		return
	if world and not audio.quiet:
		var state = world.battle.s
		audio.scene(page=="battle" and state.result=="",state.phase==1,state.limit-state.round<2,Data.OPS[state.stage].weather=="rain")
	toast_time = maxf(0.0,toast_time-delta)
	pad.tick(self,delta)
	if page == "battle" and not modal and not busy and not testing:
		var dir = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		if dir.length_squared() > 0.0:
			world.pan(dir.normalized()*delta*15.5)
		if not pad.enabled and view_backup.is_empty() and target < 0 and (world.focus.distance_to(world.target_focus)>0.02 or absf(world.zoom-world.target_zoom)>0.02 or absf(world.yaw-world.target_yaw)>0.01):
			_update_hover(ui.mouse)

# Observation mode uses the actual board and rigs. Keep pending commands and
# every tactical camera setting intact, including the lowered-wall switch.
func _view_model(id):
	if id < 0 or id >= 4 or not world.rigs.has(id): return
	var actor = world.rigs[id]
	world.target_focus = actor.position+Vector3.UP*(0.77 if actor.at_cover else 0.99)
	world.target_yaw = actor.facing+PI-0.52
	world.pitch = deg_to_rad(19)
	world.target_zoom = 3.05
	world.snap()

func _toggle_view():
	dragging = false
	if view_backup.is_empty():
		view_backup = {"focus":world.target_focus,"zoom":world.target_zoom,"yaw":world.target_yaw,
			"pitch":world.pitch,"cut":world.cover_cut}
		ui.hide()
		world.set_cut(false)
		_view_model(active)
	else:
		world.target_focus = view_backup.focus
		world.target_zoom = view_backup.zoom
		world.target_yaw = view_backup.yaw
		world.pitch = view_backup.pitch
		world.set_cut(view_backup.cut)
		view_backup.clear()
		world.snap()
		ui.show()

func _inspect(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var code = event.keycode
		match code:
			KEY_ESCAPE, KEY_F3: _toggle_view()
			KEY_F11: choose("window")
			KEY_Q: world.turn(-1)
			KEY_E: world.turn(1)
			KEY_X: world.set_cut(not world.cover_cut)
			KEY_HOME: _view_model(active)
			KEY_R: world.target_focus.y = minf(6.0,world.target_focus.y+0.25)
			KEY_F: world.target_focus.y = maxf(0.0,world.target_focus.y-0.25)
			_:
				if code >= KEY_1 and code <= KEY_4:
					_view_model(code-KEY_1)
	elif event is InputEventMouseMotion and dragging:
		world.target_yaw -= event.relative.x*0.007
		world.pitch = clampf(world.pitch+event.relative.y*0.005,0.045,1.5)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_LEFT]:
			dragging = event.pressed
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_RIGHT: _toggle_view()
				MOUSE_BUTTON_WHEEL_UP: world.target_zoom = maxf(1.15,world.target_zoom*0.85)
				MOUSE_BUTTON_WHEEL_DOWN: world.target_zoom = minf(46.0,world.target_zoom/0.85)

func _input(event):
	if closing or not ui or not world:
		return
	if pad.handle(self,event):
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		pad.disable()
	if not view_backup.is_empty():
		_inspect(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_key(KEY_ENTER if event.keycode == KEY_KP_ENTER else event.keycode)
	elif event is InputEventMouseMotion:
		ui.mouse = event.position
		if rotating_suit and modal=="growth":
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				showcase.spin(event.relative.x*0.011,true)
			else:
				rotating_suit = false
		if dragging and not modal and page == "battle":
			if busy: playback.manual()
			world.pan(-event.relative*0.034)
		_update_hover(event.position)
	elif event is InputEventMouseButton:
		ui.mouse = event.position
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			rotating_suit = false
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if modal:
				_back()
			elif page == "battle" and not busy:
				cancel_target()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if ui.drawn_page != page or ui.drawn_modal != modal:
				return # The preceding input already changed screens this frame.
			var key = ui.key_at(event.position)
			if key=="spin" and modal=="growth":
				rotating_suit = true
				return
			if key:
				if key=="skip" and busy:
					playback.interrupt()
				elif not busy:
					choose(key)
			elif not ui.blocked(event.position) and not modal and page == "battle":
				_click_cell(_find_cell(event.position))
		elif page == "battle" and not modal:
			if busy and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				playback.manual()
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				world.dolly(-2.3)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				world.dolly(2.3)

func _key(code):
	if code == KEY_F11:
		choose("window")
		return
	if busy:
		if code==KEY_SPACE: playback.interrupt()
		return
	if modal:
		if code == KEY_ESCAPE or (modal=="guide" and code == KEY_F1):
			_back()
		elif modal=="guide":
			manual.keyboard(code)
		elif code==KEY_ENTER and modal=="trained":
			choose("practice_free")
		elif code==KEY_ENTER and modal=="drill_over":
			choose("practice_restart")
		elif modal=="growth":
			match code:
				KEY_T: _back()
				KEY_LEFT: choose("prev_member")
				KEY_RIGHT: choose("next_member")
				KEY_Q: choose("spin_left")
				KEY_E: choose("spin_right")
				KEY_1: choose("promote_0")
				KEY_2: choose("promote_1")
		elif code == KEY_ENTER and modal in ["promote","end","leave","quit","repeat","charge","deploy"]:
			choose("confirm")
		return
	if code == KEY_F1:
		modal = "guide"
		return
	if page == "title":
		if code == KEY_ENTER:
			choose("new" if saved.is_empty() else "resume")
		if code == KEY_ESCAPE:
			modal = "quit"
	elif page == "base":
		if code == KEY_T:
			choose("growth")
		if code == KEY_ENTER:
			choose("deploy")
		if code == KEY_ESCAPE:
			choose("home")
	elif page == "result":
		if code == KEY_ENTER or code == KEY_ESCAPE:
			_base()
	elif page == "battle":
		if code >= KEY_1 and code <= KEY_4:
			_select(code-KEY_1,active==code-KEY_1)
			return
		match code:
			KEY_ESCAPE:
				if target >= 0 or action!="move":
					cancel_target()
				else:
					modal = "pause"
			KEY_H:
				if practice: choose("practice_hint")
			KEY_M: _choose_action("move")
			KEY_F: _choose_action("pulse")
			KEY_B: _choose_action("charge")
			KEY_R: _choose_action("skill")
			KEY_O: _choose_action("watch")
			KEY_V: _choose_action("brace")
			KEY_C: _choose_action("interact")
			KEY_F3: _toggle_view()
			KEY_N: choose("route")
			KEY_G: grid = not grid
			KEY_X: world.set_cut(not world.cover_cut)
			KEY_L: log_open = not log_open
			KEY_LEFT: _cycle_target(-1)
			KEY_RIGHT: _cycle_target(1)
			KEY_TAB: _select(battle.next_ready(active),false)
			KEY_ENTER: _execute()
			KEY_Q: world.turn(-1)
			KEY_E: world.turn(1)
			KEY_HOME: world.home()
			KEY_EQUAL,KEY_PLUS: world.dolly(-3)
			KEY_MINUS: world.dolly(3)
			KEY_SPACE: choose("end")
