extends RefCounted

# Executed by the packaged application only with explicit QA flags.
# Tests use their own save basename and never touch a campaign in progress.
const Board = preload("res://core/board.gd")
var app
var renders = false
var failed = false
var folder = ""
var comparison_camera = {}

func _check(condition,what):
	if not condition:
		failed = true
		printerr("Entry check failed: ",what)
	return condition

func _frame():
	await app.get_tree().process_frame
	if renders:
		await RenderingServer.frame_post_draw

# Keep development frames in memory. For the release build keep exactly
# two unedited renderings of the same view on the primary display job.
func _render_check(tag):
	if not renders:
		return
	app.toast_time = 0.0
	app.ui.mouse = Vector2(-100,-100)
	await _frame()
	var img = app.get_viewport().get_texture().get_image()
	if not _check(img != null and img.get_width() >= 1024,tag+" frame"):
		return
	var darkest = 1.0
	var brightest = 0.0
	for y in range(9,img.get_height(),22):
		for x in range(11,img.get_width(),23):
			var value = img.get_pixel(x,y).get_luminance()
			darkest = minf(darkest,value)
			brightest = maxf(brightest,value)
	_check(brightest-darkest>0.14,tag+" nonblank frame")
	if app.modal=="growth":
		_studio_test()
	var version = str(ProjectSettings.get_setting("application/config/version",""))
	if version in ["0.2.0","1.0.0"] and OS.get_environment("ASHLINE_PRESS_SHOTS")=="1" and tag in ["01-title","02-operations","03-district","04-breach","05-aftermath","12-waterfront","38-growth","40-cover","41-open"]:
		_check(img.save_png(folder.path_join(tag+".png"))==OK,tag+" png")
	print("FRAME_OK ",tag," ",img.get_size())

func _studio_test():
	var suit = app.showcase.get_texture().get_image()
	if not _check(suit!=null and not suit.is_empty(),"live suit viewport"):
		return
	var occupied = 0
	var bright = 0
	var total = 0
	for y in range(4,suit.get_height(),7):
		for x in range(3,suit.get_width(),7):
			var value = suit.get_pixel(x,y)
			total += 1
			if value.a>0.6:
				occupied += 1
				bright += int(value.get_luminance()>0.25)
	_check(occupied>total*0.1 and occupied<total*0.91,"visible suit and clear backing")
	_check(bright>total*0.01,"three-dimensional suit is lit")
	var bounds = suit.get_used_rect()
	_check(bounds.position.y>0,"whole helmet inside the portrait")
	print("STUDIO_CHECK member=",app.member," visible=",int(occupied*100.0/total),"% lit=",int(bright*100.0/total),"%")

func _click(pos):
	var motion = InputEventMouseMotion.new()
	motion.position = pos
	app.get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = pos
		app.get_viewport().push_input(click,true)

func _press(key):
	for pressed in [true,false]:
		var e = InputEventKey.new()
		e.keycode = key
		e.pressed = pressed
		app.get_viewport().push_input(e,true)

func _button(key):
	if renders:
		await _frame()
		var point = app.ui.center_of(key)
		if not _check(point.x > 0,"control "+key):
			return
		_click(point)
	else:
		app.choose(key)

func run(controller,args):
	app = controller
	if "--verify-preview" in args:
		if "--copy-preview" in args:
			_copy_preview()
		else:
			_resave_preview()
		return
	renders = "--capture" in args
	if renders:
		print("ASHLINE_DISPLAY ",DisplayServer.get_name().to_lower()," ",DisplayServer.window_get_size())
	folder = OS.get_environment("ASHLINE_SCREEN_DIR")
	if renders and folder.is_empty():
		printerr("Set ASHLINE_SCREEN_DIR for an isolated render test")
		app.exit_game(2)
		return
	app.prefs.speed = 2
	if "--rehearse" in args:
		if "--animated" in args:
			app.prefs.speed = 1
			Engine.time_scale = 8.0
		await _campaign()
		return
	app.dragging = true
	app.rotating_suit = true
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not app.dragging and not app.rotating_suit,"focus loss clears camera and portrait drags")
	var original_dock = app.world.docks.get_instance_id()
	await _render_check("01-title")
	await _button("settings")
	await _button("score")
	_check(not app.prefs.score and not app.audio.target.x and app.audio.target.z,"music toggles independently")
	await _button("ambient")
	_check(not app.prefs.ambient and app.audio.target==Vector4.ZERO,"disable both loops")
	await _button("score")
	_check(app.prefs.score and app.audio.target.x and not app.audio.target.z,"keep score")
	await _button("ambient")
	_check(app.prefs.ambient and app.audio.target.x and app.audio.target.z,"restore harbour")
	var volume = app.prefs.volume
	await _button("vol_down")
	_check(app.audio.amount<volume,"quieter master mix")
	await _button("vol_up")
	_check(is_equal_approx(volume,app.audio.amount),"restore master mix")
	await _button("follow")
	_check(not app.prefs.follow,"disable event camera")
	await _button("follow")
	_check(app.prefs.follow,"restore event camera")
	await _button("weather")
	_check(not app.world.atmosphere.visible,"disable rain and mist")
	await _button("weather")
	_check(app.prefs.weather and app.world.atmosphere.visible,"restore weather")
	await _button("close")
	await _button("new")
	await _button("difficulty_1")
	if not _check(app.page=="base","new campaign"):
		_finish()
		return
	await _button("person_4")
	var roster = app.campaign.duplicate(true)
	_press(KEY_T)
	_check(app.modal=="growth" and app.showcase.model.service==5,"open reserve dossier")
	_press(KEY_1)
	_check(app.modal=="growth" and app.campaign==roster,"locked paths ignore keyboard")
	if renders:
		await _frame()
		_check(app.ui.center_of("promote_0").x<0,"locked paths have no active hit target")
		await _render_check("37-reserve")
	var original_angle = app.showcase.aim
	await _button("spin_left")
	_check(not is_equal_approx(app.showcase.aim,original_angle),"rotate suit with button")
	_press(KEY_E)
	_check(is_equal_approx(app.showcase.aim,original_angle),"reverse with key")
	await _button("next_member")
	_check(app.member==5 and app.showcase.model.role==1,"inspect next member")
	_press(KEY_LEFT)
	_press(KEY_T)
	_check(app.member==4 and not app.modal and not app.showcase and app.campaign==roster,"browsing preserves squad and selection")
	await _button("swap")
	_check(app.campaign.squad[0]==4,"reserve active")
	await _button("person_0")
	await _button("swap")
	await _render_check("02-operations")
	await _button("deploy")
	if not _check(app.page=="battle","deployment"):
		_finish()
		return
	_check(original_dock == app.world.docks.get_instance_id(),"reuse terrain from the same district")
	var original_rig = app.world.rigs[3].get_instance_id()
	await _render_check("03-district")
	var unchanged = app.battle.s.duplicate(true)
	_press(KEY_N)
	_check(app.route_on and not app.course.is_empty(),"plot next mission objective")
	await _button("route")
	_check(not app.route_on and app.course.is_empty() and unchanged==app.battle.s,"no costs for guidance")
	if renders:
		for first in app.ui.card_rects:
			for second in app.ui.card_rects:
				if first < second:
					_check(not app.ui.card_rects[first].intersects(app.ui.card_rects[second]),"separate field labels")
		var high_wall = Board.at(6,8)
		_check(app.world.pick(app.world.screen(high_wall,2.77),false) == high_wall,"pick a high wall")
		_press(KEY_X)
		_check(app.world.pick(app.world.screen(high_wall,0.56),false) == high_wall,"pick a lowered wall")
		_press(KEY_X)
		var next = Board.at(5,11)
		var point = app.world.screen(next)
		_check(app._find_cell(point) == next, "reachable tile under health bar")
		_click(point)
		if not _check(app.target == next and app.prediction.has("exposure"),"route exposure panel"):
			printerr("Route selection: ",app.target," ",app.hovered," ",app.action)
			_finish()
			return
		await _render_check("08-route")
		_press(KEY_ESCAPE)
		_press(KEY_3)
		_press(KEY_F)
		_click(app.world.screen(app.battle.s.units[4].pos,0.7))
		if not _check(app.prediction.has("chance"),"attack forecast"):
			printerr("Pulse selection: ",app.target," ",app.hovered," ",app.action)
			_finish()
			return
		await _render_check("09-pulse")
		_press(KEY_ESCAPE)
	await _cover_change(false)
	_press(KEY_4)
	_press(KEY_B)
	var target = Board.at(7,8)
	if renders:
		_click(app.world.screen(target))
	else:
		app._click_cell(target)
	_check(app.target==target and app.action=="charge","forecast")
	await _render_check("04-breach")
	if renders:
		var model = app.battle.s.duplicate(true)
		var old_focus = app.world.target_focus
		_press(KEY_F3)
		_press(KEY_SPACE)
		_press(KEY_ENTER)
		_check(not app.ui.visible and model == app.battle.s,"inspection cannot spend actions")
		await _render_check("10-operator")
		_press(KEY_ESCAPE)
		_check(app.ui.visible and old_focus == app.world.target_focus and app.target == target,"pending breach survives inspection")
		await _frame()
	if not renders or OS.get_environment("ASHLINE_PRESS_SHOTS")=="1":
		await _breach_on_camera(target)
	else:
		_press(KEY_ENTER)
	_check(app.battle.s.cells[target].kind=="rubble","breach resolved")
	await _render_check("05-aftermath")
	await _cover_change(true)
	_press(KEY_ESCAPE)
	await _button("leave")
	await _button("confirm")
	if not _check(app.page=="title","save and leave"):
		_finish()
		return
	await _button("resume")
	if not _check(app.page=="battle","resume"):
		_finish()
		return
	_check(app.battle.s.cells[target].kind=="rubble" and app.battle.s.units[3].charges==1,"destruction persists")
	_check(app.world.docks.get_instance_id()==original_dock and app.world.docks.is_visible_in_tree(),"same quay through reload")
	_check(app.world.rigs[3].get_instance_id()!=original_rig and not app.world.hit_boxes.has(target),"fresh rig and cleared cover")
	_press(KEY_1)
	var tile = Board.at(5,11)
	if renders:
		await _frame()
		_click(app.world.screen(tile))
	else:
		app._click_cell(tile)
	_press(KEY_KP_ENTER)
	_check(app.battle.s.units[0].pos==tile,"keypad Enter confirms movement")
	await _follow_enemy()
	_check(app.battle.s.round==2,"opposition turn")
	if renders:
		app.world.target_zoom = 16.4
		app.world.target_focus = app.world.location(Board.at(7,9))
		app.world.pitch = 0.71
		app.world.snap()
		await _render_check("06-close")
		var before_manual = app.battle.s.duplicate(true)
		_press(KEY_F1)
		await _render_check("07-guide")
		await _button("manual_tab_1")
		_check(app.manual.page==1 and app.manual.diagram.preview.chance==51,"interactive cover example")
		_press(KEY_E)
		_check(app.manual.diagram.preview.chance==33,"full cover case")
		await _button("manual_case_2")
		_check(not app.manual.diagram.preview.legal,"continuous wall case")
		await _render_check("manual-cover")
		_press(KEY_E)
		_check(app.manual.diagram.preview.chance==73,"flank in manual")
		_press(KEY_E)
		_check(app.manual.diagram.preview.cover==0,"cleared wall in manual")
		for j in range(2,5):
			_press(KEY_RIGHT)
			_check(app.manual.page==j,"manual page "+str(j))
			await _render_check("manual-"+str(j))
		_press(KEY_1)
		_press(KEY_ESCAPE)
		_check(app.battle.s==before_manual and not app.modal,"manual preserves live board")
	await _retry()
	var press = renders and OS.get_environment("ASHLINE_PRESS_SHOTS") == "1"
	if press and not failed:
		await _harbor()
	if not failed:
		await _first_promotion()
	if not failed:
		await _profiles()
	if not failed:
		await _drill()
	if press and not failed:
		await _survey()
	if renders and not failed:
		await _controller()
	_finish()

func _pad_press(button):
	for pressed in [true,false]:
		var event = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = pressed
		app.get_viewport().push_input(event,true)

func _pad_axis(axis,value):
	var event = InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	app.get_viewport().push_input(event,true)

func _pad_pick(key):
	for frame in 3:
		await _frame()
		if not app.pad.current_options(app).is_empty():
			break
	var options = app.pad.current_options(app)
	for i in options.size():
		if options[app.pad.focus_index(app,options)][0]==key:
			_pad_press(JOY_BUTTON_A)
			return true
		_pad_press(JOY_BUTTON_DPAD_DOWN)
	return _check(false,"controller can reach %s (%s/%s, options %s, focus %s)" % [key,app.page,app.modal,options.map(func(item): return item[0]),app.pad.selected])

func _controller():
	app.profile_root += "-controller"
	app.prefs.profile = 0
	app.archive = app._book(0)
	app._title()
	if not await _pad_pick("new"):
		return
	if not await _pad_pick("difficulty_1"):
		return
	_check(app.page=="base","controller creates campaign")
	if not await _pad_pick("deploy"):
		return
	_check(app.page=="battle","controller deploys squad")
	if app.page!="battle":
		return
	_pad_press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(app.active==1,"controller changes squad member")
	var yaw = app.world.target_yaw
	var zoom = app.world.target_zoom
	var focus = app.world.target_focus
	_pad_axis(JOY_AXIS_LEFT_X,0.1)
	app.pad.tick(app,0.1)
	_check(app.world.target_focus==focus,"controller camera deadzone")
	_pad_axis(JOY_AXIS_LEFT_X,0.75)
	_pad_axis(JOY_AXIS_RIGHT_X,0.75)
	_pad_axis(JOY_AXIS_RIGHT_Y,-0.75)
	app.pad.tick(app,0.1)
	_check(app.world.target_focus!=focus and app.world.target_yaw!=yaw and app.world.target_zoom!=zoom,"controller pans, rotates and zooms the camera")
	_pad_axis(JOY_AXIS_LEFT_X,0.0)
	_pad_axis(JOY_AXIS_RIGHT_X,0.0)
	_pad_axis(JOY_AXIS_RIGHT_Y,0.0)
	_pad_press(JOY_BUTTON_Y)
	_check(app.action!="move","controller chooses another action")
	_pad_press(JOY_BUTTON_X)
	_check(app.action=="move","controller returns to Move")
	_pad_press(JOY_BUTTON_BACK)
	_check(app.pad.menu_mode,"controller opens field controls")
	_pad_press(JOY_BUTTON_BACK)
	_check(not app.pad.menu_mode,"controller returns to the grid")
	var start = app.battle.s.units[app.active].pos
	var tile = -1
	for button in app.pad.DIRECTIONS:
		var p = Board.point(start)+app.pad.DIRECTIONS[button]
		var k = Board.at(p.x,p.y)
		if k>=0 and app.battle.forecast(app.active,"move",k).legal:
			_pad_press(button)
			tile = k
			break
	if not _check(tile>=0 and app.pad.cursor==tile,"controller selects legal grid tile"):
		return
	_pad_press(JOY_BUTTON_A)
	_check(app.target==tile and app.battle.s.units[1].pos==start,"controller previews before confirming")
	_pad_press(JOY_BUTTON_A)
	while app.busy:
		await _frame()
	_check(app.battle.s.units[1].pos==tile,"controller confirms move")
	_pad_press(JOY_BUTTON_RIGHT_STICK)
	_check(app.modal=="end","controller opens end-turn confirmation")
	_pad_press(JOY_BUTTON_B)
	_check(app.modal=="" and app.battle.s.round==1,"controller cancels end turn")
	_pad_press(JOY_BUTTON_START)
	_check(app.modal=="pause","controller opens pause menu")
	if not await _pad_pick("leave"):
		return
	if not await _pad_pick("confirm"):
		return
	_check(app.page=="title","controller saves and returns to title")
	if not await _pad_pick("resume"):
		return
	_check(app.page=="battle" and app.battle.s.units[1].pos==tile,"controller resumes saved position")
	_pad_press(JOY_BUTTON_RIGHT_STICK)
	if not await _pad_pick("confirm"):
		return
	while app.busy:
		await _frame()
	_check(app.page=="battle" and app.battle.s.round==2,"controller completes the first turn")
	_press(KEY_M)
	_check(not app.pad.enabled,"keyboard input returns to keyboard and mouse mode")
	if not failed:
		print("ASHLINE_CONTROLLER_OK")


func _follow_enemy():
	var control = app.Mission.new().restore(app.battle.s.duplicate(true))
	control.end_turn()
	while control.s.phase==1 and not control.s.result:
		control.enemy_step()
	var w = app.world
	w.target_focus = w.location(Board.at(0,13))
	w.target_zoom = 7.6
	w.snap()
	var original = w.target_focus
	app.prefs.speed = 0
	_press(KEY_SPACE)
	_press(KEY_ENTER)
	var frames = 0
	var elapsed = 0.0
	while app.busy and (not app.playback.headline or not app.playback.pans) and elapsed<5.0:
		await _frame()
		frames += 1
		elapsed += app.get_process_delta_time()
	_check(app.busy and app.playback.pans>0 and w.target_focus!=original,"follow an otherwise offscreen activation")
	_press(KEY_SPACE)
	_check(app.playback.skipped,"keyboard interrupts playback")
	while app.busy and elapsed<9.0:
		await _frame()
		frames += 1
		elapsed += app.get_process_delta_time()
	_check(not app.busy and w.target_zoom==7.6 and w.target_focus==original,"restore player framing after enemy turn")
	_check(control.s==app.battle.s,"same opposition result with and without playback")
	app.prefs.speed = 2
	w.home()
	print("ASHLINE_TRACKING_OK pans=",app.playback.pans," frames=",frames)

# One route, one viewpoint, one change to the field. Exercise the UI before
# and after the real breach instead of rendering a synthetic comparison.
func _cover_change(after):
	var b = app.battle
	var w = app.world
	var active = app.active
	var state = b.s.duplicate(true)
	var spot = Board.at(7,9)
	_press(KEY_1)
	w.target_focus = w.location(spot)+Vector3(0.78,0.29,-0.94)
	w.target_zoom = 21.8
	w.target_yaw = deg_to_rad(18.0)
	w.pitch = deg_to_rad(53.5)
	w.snap()
	if renders:
		await _frame()
		_click(w.screen(spot))
	else:
		app._click_cell(spot)
	var p = app.prediction
	if _check(app.target==spot and p.has("exposure"),"matched route preview"):
		var view = {"transform":w.cam.global_transform,"lens":w.cam.fov,"cell":spot,"operator":app.active}
		if after:
			_check(comparison_camera==view,"fixed camera and operator across breach")
		else:
			comparison_camera = view
		_check(p.exposure.cover==([1,0,0] if after else [0,0,1]),"full cover becomes direct exposure")
		_check(b.preview(0,"move",Board.at(7,8)).legal==after,"newly opened route through rubble")
		_check(b.s==state,"comparing a move never spends AP or changes the field")
		await _render_check("41-open" if after else "40-cover")
		print("ROUTE_COMPARISON ",p.exposure.cover," x7 y9 after=",after)
	if app.target>=0: _press(KEY_ESCAPE)
	_press(KEY_1+active)
	w.home()

func _breach_on_camera(target):
	var w = app.world
	w.target_focus = w.location(target)+Vector3(-0.39,0.87,0)
	w.target_yaw = 0.61
	w.target_zoom = 8.14
	w.pitch = 0.603
	w.snap()
	app.ui.visible = false
	app.prefs.speed = 0
	# The software renderer can spend more than a second drawing one
	# frame. Compare against the same simulation clock as the effects.
	Engine.time_scale = 1.0 if renders else 3.0
	_press(KEY_ENTER)
	var elapsed = 0.0
	while app.busy and app.fx.fragments.is_empty() and elapsed<3.0:
		await _frame()
		elapsed += app.get_process_delta_time()
	var count = app.fx.fragments.size()
	var contact = elapsed
	if _check(count>0,"fragments on contact"):
		while not app.fx.fragments.is_empty() and app.fx.fragments.front().age<0.075 and elapsed<4.0:
			await _frame()
			elapsed += app.get_process_delta_time()
		await _render_check("34-collapse")
	Engine.time_scale = 2.0
	while (app.busy or not app.fx.fragments.is_empty()) and elapsed-contact<4.0:
		await _frame()
		elapsed += app.get_process_delta_time()
	Engine.time_scale = 1.0
	_check(not app.busy and app.fx.fragments.is_empty(),"transient effects retired")
	print("COLLAPSE fragments=",count," remaining=",app.fx.fragments.size()," clock=",elapsed-contact)
	_check(not w.hit_boxes.has(target) and w.fixtures[target].name.begins_with("rubble"),"collision proxy removed")
	w.target_zoom = 6.14
	w.pitch = 0.621
	w.snap()
	await _render_check("35-breach")
	app.prefs.speed = 2
	app.ui.visible = true
	w.home()

# Losing a mission, retrying and winning should leave exactly one reward.
# Use the same keyboard events and on-screen buttons on both window systems.
func _retry():
	var before = app.campaign.duplicate(true)
	for i in 17:
		if app.page!="battle":
			break
		_press(KEY_SPACE)
		if app.modal=="end":
			_press(KEY_ENTER)
	if not _check(app.page=="result" and app.battle.s.result=="loss","failure through the launcher"):
		return
	_check(app.campaign==before and app.rewards.is_empty(),"failure awards nothing")
	await _render_check("20-loss")
	await _button("retry")
	_check(app.page=="battle" and app.battle.s.round==1,"retry from first turn")
	_check(app.battle.s.destroyed==0 and app.campaign==before,"restore cover and same crew")

func _profiles():
	var original = app.saved.duplicate(true)
	await _button("new")
	await _button("difficulty_2")
	_check(app.modal=="replace","used slot asks before replacement")
	_press(KEY_ENTER)
	_check(app.page=="title" and app.modal=="replace","Enter alone cannot replace progress")
	_press(KEY_KP_ENTER)
	_check(app.page=="title" and app.modal=="replace","keypad Enter alone cannot replace progress")
	_press(KEY_ESCAPE)
	_check(app.archive.read_save()==original,"cancel replacement")
	await _button("profiles")
	await _render_check("29-profiles")
	await _button("copy_1")
	_check(app.prefs.profile==1 and app.saved==original,"copy to the selected empty slot")
	await _button("new")
	await _button("difficulty_2")
	await _button("confirm")
	_check(app.page=="base" and app.campaign.difficulty==2 and app.campaign.stage==0,"replace the copy only")
	_check(app.archive._read(app.archive.base+".bak")==original,"first overwrite retains previous backup")
	await _button("home")
	await _button("profiles")
	await _button("record_2")
	_check(app.prefs.profile==2 and app.saved.is_empty(),"third slot independent")
	await _button("new")
	await _button("difficulty_0")
	await _button("home")
	await _button("profiles")
	await _button("record_0")
	_check(app.prefs.profile==0 and app.saved==original,"original slot still holds promoted squad")
	if not failed:
		print("ASHLINE_PROFILES_OK")

func _slot_hashes():
	var files = {}
	for i in app.PROFILE_COUNT:
		var book = app._book(i)
		for ext in [".json",".bak",".new"]:
			var path = book.base+ext
			if FileAccess.file_exists(path):
				files[path] = FileAccess.get_sha256(path)
	return files

func _drill():
	var hashes = _slot_hashes()
	var prior = app.saved.duplicate(true)
	await _button("drill")
	if not _check(app.practice!=null and app.page=="battle","training from title"): return
	_press(KEY_SPACE)
	_check(app.modal=="" and app.practice.index==0,"cannot end early in guided mode")
	var before = app.battle.s.duplicate(true)
	app._click_cell(Board.at(5,11))
	_press(KEY_ENTER)
	_check(app.battle.s==before and app.practice.index==0,"unexpected action cannot spend an AP")
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	await _button("practice_restart")
	_check(app.practice.index==0 and app.battle.s==before,"practice can restart without a campaign reset")
	for i in app.practice.LESSONS.size():
		if not _check(app.practice.index==i,"advance lesson "+str(i+1)): return
		var step = app.battle.s.duplicate(true)
		if i==0 and renders:
			await _frame()
			_click(app.world.screen(app.practice.position))
		elif i==7 or i==10:
			_press(KEY_3)
			_press(KEY_F if i==7 else KEY_R)
			if not _check(not app.aim.is_empty(),"live candidates in lesson "+str(i+1)): return
			var options = app.aim.keys()
			_press(KEY_LEFT)
			_check(app.prediction.target==options[-1],"wrap to last legal target")
			await _button("aim_next")
			_check(app.prediction.target==options.front(),"wrap back to first with pointer")
			for n in options.size():
				var current = options[n]
				_check(app.prediction==app.aim[current],"target and forecast move together")
				_press(KEY_RIGHT)
			if renders:
				await _frame()
				for id in options:
					if app.ui.card_rects.has(id):
						var pt = app.ui.card_rects[id].get_center()
						_check(app._find_cell(pt)==app.aim[id].pos,"legal target can be picked by its card")
			for n in options.size():
				if app.practice.ready(app): break
				_press(KEY_RIGHT)
			if i==10: print("ASHLINE_TARGETS_OK pulse and reconnection")
		elif i==2 or i==8:
			await _button("practice_hint")
		else:
			_press(KEY_H)
		if i==9:
			_check(app.modal=="end","end of training turn needs confirmation")
		else:
			if not _check(app.practice.ready(app),"prepare ordinary command "+str(i+1)): return
			_check(app.battle.s==step,"guidance only selects, never performs")
		if i==0 or i==3 or i==4:
			var expected = {0:[0,0,1],3:[1,0,0],4:[0,1,0]}[i]
			_check(app.prediction.exposure.cover==expected,"training uses actual cover")
		if i==3:
			_press(KEY_ESCAPE)
			_check(app.battle.s==step,"cancel exposed movement at no cost")
		else:
			_press(KEY_ENTER)
		if i==2:
			_check(app.battle.s.destroyed==3,"real training breach")
		if i==6:
			_check(app.battle.s.units[0].shield==3,"dome protects runner")
		if i==9:
			_check(app.battle.s.round==2 and app.battle.living(0).size()==4,"survive using cover and support")
	_check(app.modal=="trained" and _slot_hashes()==hashes,"graduation never rewrites the campaign")
	await _button("practice_free")
	_check(app.practice.free_play and not app.modal,"continue in free practice")
	_press(KEY_1)
	_press(KEY_V)
	_press(KEY_ENTER)
	_check(app.battle.s.units[0].brace,"ordinary free command")
	_press(KEY_ESCAPE)
	await _button("drill_exit")
	_check(app.page=="title" and not app.practice and app.saved==prior and _slot_hashes()==hashes,"leave practice preserving every save and backup")
	if not failed:
		print("ASHLINE_PRACTICE_OK 11 lessons protected_files=",hashes.size())

func _first_promotion():
	await _play_stage()
	if not _check(app.page=="result" and app.battle.s.result=="win","successful retry"):
		return
	_check(app.campaign.sorties==1 and app.campaign.stage==1 and app.campaign.record.size()==1,"settled exactly once")
	await _render_check("26-result")
	await _button("base")
	await _button("person_0")
	await _render_check("27-rank")
	await _button("growth")
	_press(KEY_LEFT)
	_check(app.member==7,"wrap through reserves")
	await _button("next_member")
	_check(app.member==0 and app.slot==0,"wrap back to active member")
	await _render_check("38-growth")
	await _button("promote_0")
	_check(app.modal=="promote","confirm a branch")
	_press(KEY_ESCAPE)
	_check(app.modal=="growth" and app.campaign.roster[0].perks.is_empty(),"cancel first branch")
	await _button("promote_1")
	await _render_check("28-branch")
	await _button("confirm")
	_check(app.modal=="growth" and app.campaign.roster[0].perks==[1] and app.showcase.model.grade==1,"commit second branch")
	await _render_check("39-qualified")
	await _button("close")
	_check(not app.modal and not app.showcase,"dismiss dossier")
	await _button("home")
	await _button("resume")
	_check(app.page=="base" and app.campaign.stage==1 and app.campaign.roster[0].perks==[1],"resume the next mission with the chosen branch")
	await _button("home")
	if not failed:
		print("ASHLINE_RETRY_OK")


# Render real mission starts independently of the main input-driven exercise.
# Only the wider X11 press pass needs additional stills for the art review.
func _harbor():
	_press(KEY_F3)
	var w = app.world
	w.target_focus = Vector3(-19.8,0.05,1.36)
	w.target_yaw = -0.97
	w.target_zoom = 9.4
	w.pitch = 0.59
	w.snap()
	await _render_check("11-launch")
	w.target_focus = Vector3(8.61,-0.1,-16.0)
	w.target_yaw = 1.93
	w.target_zoom = 15.83
	w.pitch = 0.43
	w.snap()
	await _render_check("12-waterfront")
	_press(KEY_ESCAPE)

func _survey():
	var inspected = {}
	var w
	for index in range(1,app.Data.OPS.size()):
		app.campaign = app.Campaign.create()
		app.campaign.stage = index
		var old_dock = app.world.docks.get_instance_id()
		app._deploy()
		_check(app.world.docks.get_instance_id()!=old_dock,"different district replaces the quay")
		await _frame()
		var tag = app.Data.OPS[index].weather
		await _render_check("%02d-%s" % [12+index,tag])
		if index==3:
			_press(KEY_N)
			await _render_check("36-course")
			_press(KEY_N)
		if index==2:
			var before = app.battle.s.duplicate(true)
			var pads = app.battle.incoming()
			for pad in pads:
				await _button("incoming")
				_check(app.world.target_focus == app.world.location(pad.pos),"focus next arrival")
			_check(before == app.battle.s,"inspecting an arrival spends no actions")
			_press(KEY_HOME)
		_press(KEY_F3)
		w = app.world
		w.target_focus = Vector3(0.4,0.9,-1.8)
		w.target_yaw = [-0.35,-0.34,0.89,-2.74,-0.56,2.38][index]
		w.target_zoom = 16.2
		w.pitch = 0.54
		w.snap()
		await _render_check("%02d-%s-detail" % [12+index,tag])
		w.target_focus = w.location(app.battle.s.sites[0])+Vector3.UP*0.94
		w.target_yaw = 0.43 if index!=1 else 0.81
		w.target_zoom = 4.16
		w.pitch = 0.51
		w.snap()
		await _render_check("%02d-objective" % [20+index])
		for u in app.battle.living(1):
			if inspected.has(u.role) or index!=[1,3,4,5][u.role]:
				continue
			inspected[u.role] = true
			var rig = w.rigs[u.id]
			w.target_focus = rig.position+Vector3.UP*[0.637,0.522,0.742,0.931][u.role]
			w.target_yaw = rig.rotation.y+PI-(0.27 if u.role==2 else 0.49)
			w.target_zoom = [2.46,2.19,2.67,2.78][u.role]
			w.pitch = 0.32
			w.snap()
			await _render_check("%02d-%s" % [30+u.role,app.Data.FOES[u.role].tag.to_lower()])
		_press(KEY_ESCAPE)
		if index==1:
			# Leave the initial crew on deck until the first shell is charging.
			# Use only the public turn command. No injected combat state.
			for i in 3:
				_press(KEY_SPACE)
				if app.modal=="end":
					_press(KEY_ENTER)
				if app.page!="battle":
					break
				var sources = app.battle.echo_sources()
				if sources.is_empty():
					continue
				await _render_check("18-warning")
				var before = app.battle.s.duplicate(true)
				await _button("echo")
				_check(before==app.battle.s and app.world.target_focus==app.world.location(sources[0].echo),"inspect a pending wave")
				app.world.snap()
				await _render_check("19-echo")
				break
	_check(inspected.size()==4,"all fleet models in their districts")

func _copy_preview():
	if not _check(not app.saved.is_empty() and app.prefs.profile == 0, "valid preview in slot 01"):
		app.exit_game(1)
		return
	var before = app.saved.duplicate(true)
	app.choose("profiles")
	app.choose("copy_1")
	_check(app.prefs.profile == 1 and app.saved == before, "copy preview to slot 02")
	if not failed:
		print("ASHLINE_PREVIEW_COPY_OK")
	app.exit_game(1 if failed else 0)

func _resave_preview():
	if not _check(not app.saved.is_empty() and app.archive.notice == "", "valid preview save"):
		app.exit_game(1)
		return
	var before = app.saved.duplicate(true)
	_press(KEY_ENTER) # Resume through the title screen, which also autosaves.
	var deployed = not before.battle.is_empty()
	_check(app.page == ("battle" if deployed else "base"),"restored scene")
	_check(app.campaign == before.campaign,"roster, squad, skills, campaign")
	if deployed and app.battle:
		_check(app.battle.s == before.battle,"restored field state")
	_check(app.archive.notice == "", "resave error")
	if not failed:
		print("ASHLINE_RESAVE_OK")
	app.exit_game(1 if failed else 0)

func _play_stage():
	var pilot = preload("res://tests/pilot.gd")
	var commands = 0
	while app.page=="battle" and commands < 220:
		commands += 1
		var cmd = pilot.choose(app.battle)
		if cmd[1]=="end":
			_press(KEY_SPACE)
			if app.modal == "end":
				_press(KEY_ENTER)
			while app.busy:
				await app.get_tree().process_frame
			continue
		var who = cmd[0]
		_press(KEY_1+who)
		var keys = {"move":KEY_M,"pulse":KEY_F,"charge":KEY_B,"skill":KEY_R,"interact":KEY_C,"watch":KEY_O,"brace":KEY_V}
		_press(keys[cmd[1]])
		if app.target < 0:
			app._click_cell(cmd[2])
		if not _check(app.target>=0,"forecast "+str(cmd)):
			break
		_press(KEY_ENTER)
		if app.modal=="charge":
			_press(KEY_ENTER)
		if app.busy:
			while app.busy:
				await app.get_tree().process_frame
		if app.battle.s.carrier>=0:
			var torso = app.world.rigs[app.battle.s.carrier].torso
			_check(app.world.payload!=null and app.world.payload.get_parent()==torso,"model attached to carrier")
			_check(not app.world.markers[0].visible,"no duplicate cylinder left on ground")
	return commands

func _campaign():
	var data = preload("res://core/catalog.gd")
	app.choose("new")
	app.choose("difficulty_1")
	for stage in data.OPS.size():
		if not _check(app.page=="base" and app.campaign.stage==stage,"operation select "+str(stage)):
			break
		app.choose("deploy")
		if not _check(app.page=="battle","deploy with no pending promotions"):
			break
		var commands = await _play_stage()
		if not _check(app.page=="result" and app.battle.s.result=="win","playable result "+str(stage)):
			break
		print("FIELD TEST ",stage+1,"  commands=",commands,"  turns=",app.battle.s.round)
		_press(KEY_ENTER)
		for id in app.campaign.squad:
			var m = app.campaign.roster[id]
			if data.ready_for_promotion(m):
				app.choose("person_"+str(id))
				app.choose("promote_"+str((m.role+m.perks.size())%2))
				_press(KEY_ENTER)
		var expected = app.campaign.duplicate(true)
		app.choose("home")
		app.choose("resume")
		if not _check(app.campaign==expected,"deployment and promotion after restart"):
			break
	_check(app.campaign.get("completed",false),"final campaign completion")
	if not failed:
		print("ASHLINE_REHEARSAL_OK")
	_finish()


func _finish():
	if renders and not failed:
		var layers = app.audio.layers
		if _check(layers.size()==4,"four live stereo layers"):
			for p in layers: _check(p.playing and p.stream.stereo,"loop still playing")
			var phase = []
			AudioServer.lock()
			for i in 2: phase.append(layers[i].get_playback_position())
			AudioServer.unlock()
			_check(absf(phase[0]-phase[1])<0.002,"music layers in phase")
			print("ASHLINE_AUDIO_OK layers=",layers.size()," phase=",phase)
	if app.profile_root.begins_with("user://qa-"):
		for i in app.PROFILE_COUNT:
			var book = app._book(i)
			for ext in [".json",".bak",".new"]:
				if FileAccess.file_exists(book.base+ext):
					DirAccess.remove_absolute(book.base+ext)
	if not failed:
		print("ASHLINE_CAPTURE_OK" if renders else "ASHLINE_SMOKE_OK")
	app.exit_game(1 if failed else 0)
