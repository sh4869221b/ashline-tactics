extends RefCounted

# Keyboard, pointer and controller routing.
# Main owns the session state and node lifetime.

static func _process(app,delta):
	if app.closing:
		return
	if app.world and not app.audio.quiet:
		var state = app.world.battle.s
		app.audio.scene(app.page=="battle" and state.result=="",state.phase==1,state.limit-state.round<2,app.Data.OPS[state.stage].weather=="rain")
	app.toast_time = maxf(0.0,app.toast_time-delta)
	app.pad.tick(app,delta)
	if app.page == "battle" and not app.modal and not app.busy and not app.testing:
		var dir = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		if dir.length_squared() > 0.0:
			app.world.pan(dir.normalized()*delta*15.5)
		if not app.pad.enabled and app.view_backup.is_empty() and app.target < 0 and (app.world.focus.distance_to(app.world.target_focus)>0.02 or absf(app.world.zoom-app.world.target_zoom)>0.02 or absf(app.world.yaw-app.world.target_yaw)>0.01):
			app._update_hover(app.ui.mouse)

static func _inspect(app,event):
	if event is InputEventKey and event.pressed and not event.echo:
		var code = event.keycode
		match code:
			KEY_ESCAPE, KEY_F3: app._toggle_view()
			KEY_F11: app.choose("window")
			KEY_Q: app.world.turn(-1)
			KEY_E: app.world.turn(1)
			KEY_X: app.world.set_cut(not app.world.cover_cut)
			KEY_HOME: app._view_model(app.active)
			KEY_R: app.world.target_focus.y = minf(6.0,app.world.target_focus.y+0.25)
			KEY_F: app.world.target_focus.y = maxf(0.0,app.world.target_focus.y-0.25)
			_:
				if code >= KEY_1 and code <= KEY_4:
					app._view_model(code-KEY_1)
	elif event is InputEventMouseMotion and app.dragging:
		app.world.target_yaw -= event.relative.x*0.007
		app.world.pitch = clampf(app.world.pitch+event.relative.y*0.005,0.045,1.5)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_LEFT]:
			app.dragging = event.pressed
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_RIGHT: app._toggle_view()
				MOUSE_BUTTON_WHEEL_UP: app.world.target_zoom = maxf(1.15,app.world.target_zoom*0.85)
				MOUSE_BUTTON_WHEEL_DOWN: app.world.target_zoom = minf(46.0,app.world.target_zoom/0.85)

static func _input(app,event):
	if app.closing or not app.ui or not app.world:
		return
	if app.pad.handle(app,event):
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		app.pad.disable()
	if not app.view_backup.is_empty():
		app._inspect(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		app._key(KEY_ENTER if event.keycode == KEY_KP_ENTER else event.keycode)
	elif event is InputEventMouseMotion:
		app.ui.mouse = event.position
		if app.rotating_suit and app.modal=="growth":
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				app.showcase.spin(event.relative.x*0.011,true)
			else:
				app.rotating_suit = false
		if app.dragging and not app.modal and app.page == "battle":
			if app.busy: app.playback.manual()
			app.world.pan(-event.relative*0.034)
		app._update_hover(event.position)
	elif event is InputEventMouseButton:
		app.ui.mouse = event.position
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			app.dragging = event.pressed
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			app.rotating_suit = false
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if app.modal:
				app._back()
			elif app.page == "battle" and not app.busy:
				app.cancel_target()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if app.ui.drawn_page != app.page or app.ui.drawn_modal != app.modal:
				return # The preceding input already changed screens this frame.
			var key = app.ui.key_at(event.position)
			if key=="spin" and app.modal=="growth":
				app.rotating_suit = true
				return
			if key:
				if key=="skip" and app.busy:
					app.playback.interrupt()
				elif not app.busy:
					app.choose(key)
			elif not app.ui.blocked(event.position) and not app.modal and app.page == "battle":
				app._click_cell(app._find_cell(event.position))
		elif app.page == "battle" and not app.modal:
			if app.busy and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				app.playback.manual()
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				app.world.dolly(-2.3)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				app.world.dolly(2.3)

static func _key(app,code):
	if code == KEY_F11:
		app.choose("window")
		return
	if app.busy:
		if code==KEY_SPACE: app.playback.interrupt()
		return
	if app.modal:
		if code == KEY_ESCAPE or (app.modal=="guide" and code == KEY_F1):
			app._back()
		elif app.modal=="guide":
			app.manual.keyboard(code)
		elif code==KEY_ENTER and app.modal=="trained":
			app.choose("practice_free")
		elif code==KEY_ENTER and app.modal=="drill_over":
			app.choose("practice_restart")
		elif app.modal=="growth":
			match code:
				KEY_T: app._back()
				KEY_LEFT: app.choose("prev_member")
				KEY_RIGHT: app.choose("next_member")
				KEY_Q: app.choose("spin_left")
				KEY_E: app.choose("spin_right")
				KEY_1: app.choose("promote_0")
				KEY_2: app.choose("promote_1")
		elif code == KEY_ENTER and app.modal in ["promote","end","leave","quit","repeat","charge","deploy"]:
			app.choose("confirm")
		return
	if code == KEY_F1:
		app.modal = "guide"
		return
	if app.page == "title":
		if code == KEY_ENTER:
			app.choose("new" if app.saved.is_empty() else "resume")
		if code == KEY_ESCAPE:
			app.modal = "quit"
	elif app.page == "base":
		if code == KEY_T:
			app.choose("growth")
		if code == KEY_ENTER:
			app.choose("deploy")
		if code == KEY_ESCAPE:
			app.choose("home")
	elif app.page == "result":
		if code == KEY_ENTER or code == KEY_ESCAPE:
			app._base()
	elif app.page == "battle":
		if code >= KEY_1 and code <= KEY_4:
			app._select(code-KEY_1,app.active==code-KEY_1)
			return
		match code:
			KEY_ESCAPE:
				if app.target >= 0 or app.action!="move":
					app.cancel_target()
				else:
					app.modal = "pause"
			KEY_H:
				if app.practice: app.choose("practice_hint")
			KEY_M: app._choose_action("move")
			KEY_F: app._choose_action("pulse")
			KEY_B: app._choose_action("charge")
			KEY_R: app._choose_action("skill")
			KEY_O: app._choose_action("watch")
			KEY_V: app._choose_action("brace")
			KEY_C: app._choose_action("interact")
			KEY_F3: app._toggle_view()
			KEY_N: app.choose("route")
			KEY_G: app.grid = not app.grid
			KEY_X: app.world.set_cut(not app.world.cover_cut)
			KEY_L: app.log_open = not app.log_open
			KEY_LEFT: app._cycle_target(-1)
			KEY_RIGHT: app._cycle_target(1)
			KEY_TAB: app._select(app.battle.next_ready(app.active),false)
			KEY_ENTER: app._execute()
			KEY_Q: app.world.turn(-1)
			KEY_E: app.world.turn(1)
			KEY_HOME: app.world.home()
			KEY_EQUAL,KEY_PLUS: app.world.dolly(-3)
			KEY_MINUS: app.world.dolly(3)
			KEY_SPACE: app.choose("end")
