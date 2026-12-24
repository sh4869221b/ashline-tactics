extends RefCounted

# Tactical selection, targeting and forecast.
# Main owns the session state and node lifetime.

static func cancel_target(app):
	if app.practice and app.practice.checking(app):
		app.practice.advance(app)
	app._clear()

static func _clear(app):
	app.aim = {}
	app.action = "move"
	app.target = -1
	app.hovered = -1
	app.prediction = {}

static func _replot(app):
	app.course = app.Navigation.plan(app.battle,app.active) if app.route_on and app.page=="battle" and not app.busy else {}

static func _select(app,id,recenter = true):
	if app.busy or id < 0 or id >= 4 or app.battle.s.units[id].hp <= 0:
		return
	if recenter or app.world.zoom < 21.0:
		app.world.center_on(app.battle.s.units[id].pos)
	app.active = id
	app._clear()
	app._replot()
	app.audio.cue("pick")

static func _choose_action(app,next):
	var why = app.battle.available(app.active,next)
	if why:
		app.notify(why)
		return
	app._clear()
	app.action = next
	app.aim = app.battle.aim_choices(app.active,app.action)
	var unit = app.battle.s.units[app.active]
	if app.action in ["brace","watch","interact"] or (app.action == "skill" and unit.role == 1):
		app.prediction = app.battle.forecast(app.active,app.action,unit.pos)
		app.target = app.prediction.pos
	else:
		app._update_hover(app.ui.mouse)

static func _cycle_target(app,direction):
	if app.aim.is_empty() or app.busy or app.modal or app.page!="battle": return
	var slot = app.aim.keys().find(app.prediction.get("target",-1)) if app.target>=0 else -1
	var at = posmod(slot+direction,app.aim.size()) if slot>=0 else (0 if direction>0 else app.aim.size()-1)
	var pick = app.aim.values()[at]
	app.target = pick.pos
	app.hovered = app.target
	app.prediction = pick
	app.audio.cue("pick")
	if app.prefs.follow:
		var points = []
		for k in [app.battle.s.units[app.active].pos,app.target]:
			var foot = app.world.location(k)
			points.append(foot)
			points.append(foot+Vector3.UP*2.9)
		var plan = app.playback.framing(points,app.world.target_focus,app.world.target_zoom,
			app.world.target_yaw,app.world.pitch,app.world.cam.fov,app.ui.size.x/maxf(1.0,app.ui.size.y))
		if not plan.is_empty():
			app.world.target_zoom = plan.zoom
			app.world.target_focus = plan.focus

static func _find_cell(app,pos):
	var role = app.battle.s.units[app.active].role
	if app.action == "charge":
		return app.world.pick(pos,false)
	for id in app.aim:
		if app.ui.card_rects.has(id) and app.ui.card_rects[id].has_point(pos):
			return app.aim[id].pos
	var tile = app.world.pick(pos,true,app.action == "skill" and role == 2)
	var walking = app.action == "move" or (app.action == "skill" and role == 0)
	# A bar can project directly over the next row. Never let its invisible
	# hit area capture a reachable destination or a visible actor underneath.
	if tile >= 0:
		if app.battle.occupant(tile) >= 0:
			return tile
		if walking and app.battle.routes(app.active,app.action).cost.has(tile):
			return tile
	for id in app.ui.card_rects:
		if app.ui.card_rects[id].has_point(pos) and (not walking or id >= 4):
			return app.battle.s.units[id].pos
	return tile

static func _update_hover(app,pos):
	if app.page != "battle" or app.busy or app.modal or app.target >= 0:
		return
	var current = -1 if app.ui.blocked(pos) else app._find_cell(pos)
	app._hover_cell(current)

static func _hover_cell(app,current):
	if app.hovered == current and not app.prediction.is_empty():
		return
	app.hovered = current
	if app.hovered < 0:
		app.prediction = {}
		return
	var id = app.battle.occupant(app.hovered)
	if id >= 4 and app.action == "move":
		app.prediction = app.battle.forecast(app.active,"pulse",app.hovered)
	else:
		app.prediction = app.battle.forecast(app.active,app.action,app.hovered)

static func _click_cell(app,k):
	if k < 0 or app.busy or app.modal or app.page != "battle":
		return
	if app.target == k:
		app._execute()
		return
	var id = app.battle.occupant(k)
	var unit = app.battle.s.units[app.active]
	if id >= 0 and id < 4 and app.action != "charge" and not (app.action=="skill" and unit.role == 2):
		app._select(id,id==app.active)
		return
	if app.action in ["watch","brace","interact"] or (app.action == "skill" and unit.role==1):
		app.notify("Enter で実行、右クリックで取消")
		return
	if id >= 4 and app.action=="move":
		app.action = "pulse"
		app.aim = app.battle.aim_choices(app.active,app.action)
	var p = app.battle.forecast(app.active,app.action,k)
	app.prediction = p
	app.hovered = k
	app.target = k if p.legal else -1
	if p.legal:
		app.audio.cue("pick")
	else:
		app.audio.cue("back")
		app.notify(p.reason,1.9)
