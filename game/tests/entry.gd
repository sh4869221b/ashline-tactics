extends RefCounted

# Executed by the packaged application only with explicit QA flags.
# Tests use their own save basename and never touch a campaign in progress.
const Board = preload("res://core/board.gd")
var app
var renders = false
var failed = false
var folder = ""

func _check(condition,what):
	if not condition:
		failed = true
		printerr("Entry check failed: ",what)
	return condition

func _frame():
	await app.get_tree().process_frame
	if renders:
		await RenderingServer.frame_post_draw

func _shot(tag,lossless = true):
	if not renders:
		return
	app.toast_time = 0.0
	app.ui.mouse = Vector2(-100,-100)
	await _frame()
	var img = app.get_viewport().get_texture().get_image()
	if not _check(img != null and img.get_width() >= 1024,tag+" frame"):
		return
	if lossless:
		_check(img.save_png(folder.path_join(tag+".png")) == OK,tag+" png")
	if OS.get_environment("ASHLINE_PRESS_SHOTS") == "1":
		_check(img.save_jpg(folder.path_join(tag+".jpg"),0.92) == OK,tag+" jpg")
	print("CAPTURE ",tag," ",img.get_size())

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
	var original_dock = app.world.docks.get_instance_id()
	await _shot("01-title")
	await _button("settings")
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
		await _shot("37-reserve",false)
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
	await _shot("02-operations")
	await _button("deploy")
	if not _check(app.page=="battle","deployment"):
		_finish()
		return
	_check(original_dock == app.world.docks.get_instance_id(),"reuse terrain from the same district")
	var original_rig = app.world.rigs[3].get_instance_id()
	await _shot("03-district")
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
		await _shot("08-route")
		_press(KEY_ESCAPE)
		_press(KEY_3)
		_press(KEY_F)
		_click(app.world.screen(app.battle.s.units[4].pos,0.7))
		if not _check(app.prediction.has("chance"),"attack forecast"):
			printerr("Pulse selection: ",app.target," ",app.hovered," ",app.action)
			_finish()
			return
		await _shot("09-pulse")
		_press(KEY_ESCAPE)
	_press(KEY_4)
	_press(KEY_B)
	var target = Board.at(7,8)
	if renders:
		_click(app.world.screen(target))
	else:
		app._click_cell(target)
	_check(app.target==target and app.action=="charge","forecast")
	await _shot("04-breach")
	if renders:
		var model = app.battle.s.duplicate(true)
		var old_focus = app.world.target_focus
		_press(KEY_F3)
		_press(KEY_SPACE)
		_press(KEY_ENTER)
		_check(not app.ui.visible and model == app.battle.s,"inspection cannot spend actions")
		await _shot("10-operator")
		_press(KEY_ESCAPE)
		_check(app.ui.visible and old_focus == app.world.target_focus and app.target == target,"pending breach survives inspection")
		await _frame()
	if not renders or OS.get_environment("ASHLINE_PRESS_SHOTS")=="1":
		await _breach_on_camera(target)
	else:
		_press(KEY_ENTER)
	_check(app.battle.s.cells[target].kind=="rubble","breach resolved")
	await _shot("05-aftermath")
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
	_press(KEY_ENTER)
	_check(app.battle.s.units[0].pos==tile,"movement")
	_press(KEY_SPACE)
	_press(KEY_ENTER)
	_check(app.battle.s.round==2,"opposition turn")
	if renders:
		app.world.target_zoom = 16.4
		app.world.target_focus = app.world.location(Board.at(7,9))
		app.world.pitch = 0.71
		app.world.snap()
		await _shot("06-close")
		_press(KEY_F1)
		await _shot("07-guide")
		_press(KEY_ESCAPE)
	await _retry()
	var press = renders and OS.get_environment("ASHLINE_PRESS_SHOTS") == "1"
	if press and not failed:
		await _harbor()
	if not failed:
		await _first_promotion()
	if not failed:
		await _profiles()
	if press and not failed:
		await _survey()
	_finish()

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
		await _shot("34-collapse",false)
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
	await _shot("35-breach",false)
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
	await _shot("20-loss",false)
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
	_press(KEY_ESCAPE)
	_check(app.archive.read_save()==original,"cancel replacement")
	await _button("profiles")
	await _shot("29-profiles",false)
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

func _first_promotion():
	await _play_stage()
	if not _check(app.page=="result" and app.battle.s.result=="win","successful retry"):
		return
	_check(app.campaign.sorties==1 and app.campaign.stage==1 and app.campaign.record.size()==1,"settled exactly once")
	await _shot("26-result",false)
	await _button("base")
	await _button("person_0")
	await _shot("27-rank",false)
	await _button("growth")
	_press(KEY_LEFT)
	_check(app.member==7,"wrap through reserves")
	await _button("next_member")
	_check(app.member==0 and app.slot==0,"wrap back to active member")
	await _shot("38-growth",false)
	await _button("promote_0")
	_check(app.modal=="promote","confirm a branch")
	_press(KEY_ESCAPE)
	_check(app.modal=="growth" and app.campaign.roster[0].perks.is_empty(),"cancel first branch")
	await _button("promote_1")
	await _shot("28-branch",false)
	await _button("confirm")
	_check(app.modal=="growth" and app.campaign.roster[0].perks==[1] and app.showcase.model.grade==1,"commit second branch")
	await _shot("39-qualified",false)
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
	await _shot("11-launch",false)
	w.target_focus = Vector3(8.61,-0.1,-16.0)
	w.target_yaw = 1.93
	w.target_zoom = 15.83
	w.pitch = 0.43
	w.snap()
	await _shot("12-waterfront",false)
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
		await _shot("%02d-%s" % [12+index,tag],false)
		if index==3:
			_press(KEY_N)
			await _shot("36-course",false)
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
		await _shot("%02d-%s-detail" % [12+index,tag],false)
		w.target_focus = w.location(app.battle.s.sites[0])+Vector3.UP*0.94
		w.target_yaw = 0.43 if index!=1 else 0.81
		w.target_zoom = 4.16
		w.pitch = 0.51
		w.snap()
		await _shot("%02d-objective" % [20+index],false)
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
			await _shot("%02d-%s" % [30+u.role,app.Data.FOES[u.role].tag.to_lower()],false)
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
				await _shot("18-warning",false)
				var before = app.battle.s.duplicate(true)
				await _button("echo")
				_check(before==app.battle.s and app.world.target_focus==app.world.location(sources[0].echo),"inspect a pending wave")
				app.world.snap()
				await _shot("19-echo",false)
				break
	_check(inspected.size()==4,"all fleet models in their districts")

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
	if app.profile_root.begins_with("user://qa-"):
		for i in app.PROFILE_COUNT:
			var book = app._book(i)
			for ext in [".json",".bak",".new"]:
				if FileAccess.file_exists(book.base+ext):
					DirAccess.remove_absolute(book.base+ext)
	if not failed:
		print("ASHLINE_CAPTURE_OK" if renders else "ASHLINE_SMOKE_OK")
	app.exit_game(1 if failed else 0)
