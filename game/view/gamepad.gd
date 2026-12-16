extends RefCounted

const Board = preload("res://core/board.gd")
const ACTIONS = ["move","pulse","charge","skill","watch","brace","interact"]
const DIRECTIONS = {JOY_BUTTON_DPAD_UP:Vector2i(0,-1),JOY_BUTTON_DPAD_DOWN:Vector2i(0,1),
	JOY_BUTTON_DPAD_LEFT:Vector2i(-1,0),JOY_BUTTON_DPAD_RIGHT:Vector2i(1,0)}
var enabled = false
var device = -1
var axes = Vector4.ZERO
var menu_mode = false
var cursor = -1
var battle_ref
var selected = ""
var screen = ""

func reset_motion():
	axes = Vector4.ZERO

func disconnected(id,connected):
	if not connected and id==device:
		reset_motion()
		device = -1
		enabled = false

func disable():
	enabled = false
	reset_motion()

func current_options(app):
	if app.ui.drawn_page != app.page or app.ui.drawn_modal != app.modal:
		return []
	# Some dialogs draw two controls for the same action (e.g. Close).
	var options = []
	var seen = {}
	for item in app.ui.boxes:
		if not seen.has(item[0]):
			options.append(item)
			seen[item[0]] = true
	return options

func menu(app):
	return app.page!="battle" or not app.modal.is_empty() or menu_mode

func focus_index(app,options):
	var now = app.page+"/"+app.modal
	if now!=screen:
		screen = now
		selected = ""
	for i in options.size():
		if options[i][0]==selected:
			return i
	return 0

func highlight(app):
	var options = current_options(app)
	if not menu(app) or options.is_empty():
		return Rect2()
	return options[focus_index(app,options)][1]

func _menu_button(app,code):
	var options = current_options(app)
	if options.is_empty():
		return
	var i = focus_index(app,options)
	if code == JOY_BUTTON_A:
		# In confirmations the first option is Close, never the destructive action.
		app.choose(options[i][0])
		return
	if DIRECTIONS.has(code):
		var d = DIRECTIONS[code]
		selected = options[posmod(i+d.x+d.y,options.size())][0]

func _sync_battle(app):
	if app.page!="battle":
		return
	if battle_ref!=app.battle:
		battle_ref = app.battle
		cursor = app.battle.s.units[app.active].pos
		menu_mode = false
		screen = ""

func _cursor_move(app,d):
	var p = Board.point(cursor)+d
	var k = Board.at(p.x,p.y)
	if k < 0:
		return
	cursor = k
	if app.target >= 0:
		app.target = -1
		app.prediction = {}
	app._hover_cell(cursor)
	var at = app.world.screen(cursor)
	if not Rect2(Vector2(115,128),app.ui.size-Vector2(230,259)).has_point(at):
		app.world.center_on(cursor)

func _unit_step(app,d):
	for i in range(1,4):
		var id = posmod(app.active+i*d,4)
		if app.battle.s.units[id].hp>0:
			app._select(id,true)
			cursor = app.battle.s.units[id].pos
			return

func _action_step(app,d):
	var i = ACTIONS.find(app.action)
	for n in range(1,ACTIONS.size()):
		var action = ACTIONS[posmod(i+n*d,ACTIONS.size())]
		if not app.battle.available(app.active,action):
			app._choose_action(action)
			if app.target<0:
				app._hover_cell(cursor)
			return

func handle(app,event):
	if event is InputEventJoypadMotion:
		if event.axis < 0 or event.axis > JOY_AXIS_RIGHT_Y:
			return true
		if not enabled and absf(event.axis_value)<0.25:
			return true
		if device!=event.device:
			reset_motion()
		device = event.device
		enabled = true
		axes[event.axis] = event.axis_value
		return true
	if not event is InputEventJoypadButton:
		return false
	if not event.pressed:
		return true
	if device!=event.device:
		reset_motion()
	device = event.device
	enabled = true
	var code = event.button_index
	_sync_battle(app)
	if not app.view_backup.is_empty():
		if code in [JOY_BUTTON_B,JOY_BUTTON_START]:
			app._toggle_view()
		elif code in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			app._view_model(posmod(app.active+(1 if code==JOY_BUTTON_RIGHT_SHOULDER else -1),4))
		return true
	if app.busy:
		if code==JOY_BUTTON_A:
			app.playback.interrupt()
		return true
	if code==JOY_BUTTON_B:
		if app.modal:
			app._back()
		elif menu_mode:
			menu_mode = false
		else:
			app._key(KEY_ESCAPE)
		return true
	if app.page=="battle" and not app.modal:
		if code==JOY_BUTTON_BACK:
			menu_mode = not menu_mode
			screen = ""
			return true
		if code==JOY_BUTTON_START:
			app.choose("pause")
			return true
	if menu(app):
		_menu_button(app,code)
		return true
	match code:
		JOY_BUTTON_A:
			if app.target>=0 and (app.action in ["watch","brace","interact"] or (app.action=="skill" and app.battle.s.units[app.active].role==1)):
				app._execute()
			else:
				app._click_cell(cursor)
		JOY_BUTTON_X: _action_step(app,-1)
		JOY_BUTTON_Y: _action_step(app,1)
		JOY_BUTTON_LEFT_SHOULDER: _unit_step(app,-1)
		JOY_BUTTON_RIGHT_SHOULDER: _unit_step(app,1)
		JOY_BUTTON_RIGHT_STICK: app.choose("end")
		_:
			if DIRECTIONS.has(code):
				_cursor_move(app,DIRECTIONS[code])
	return true

func _stick(v):
	var length = minf(v.length(),1.0)
	return v.normalized()*maxf(0.0,(length-0.24)/0.76)

func tick(app,dt):
	if not enabled or app.page!="battle" or app.modal or app.busy or menu_mode:
		return
	_sync_battle(app)
	var left = _stick(Vector2(axes.x,axes.y))
	var right = _stick(Vector2(axes.z,axes.w))
	if not app.view_backup.is_empty():
		app.world.pitch = clampf(app.world.pitch+right.y*dt,0.045,1.5)
	else:
		if left != Vector2.ZERO:
			app.world.pan(left*dt*15.5)
		if right.y != 0.0:
			app.world.dolly(right.y*dt*13.0)
	app.world.target_yaw -= right.x*dt*1.8
