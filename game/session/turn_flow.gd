extends RefCounted

# Action and enemy-turn orchestration.
# Main owns the session state and node lifetime.

static func _execute(app,allow_friendly = false):
	if app.target < 0 or app.busy or app.modal or app.page != "battle":
		return
	if app.practice and not app.practice.free_play:
		if app.practice.checking(app):
			app.cancel_target()
			return
		if not app.practice.ready(app):
			app.notify("演習の水色の印を確認。H で指示を選択できます。")
			return
	var p = app.battle.preview(app.active,app.action,app.target)
	if not p.legal:
		app.notify(p.reason)
		app._clear()
		return
	if p.get("friendly",false) and not allow_friendly:
		app.modal = "charge"
		return
	app.playback.begin(app.world,app.prefs)
	app.playback.remember(app.battle)
	if not app.battle.act(app.active,app.action,app.target):
		app.playback.finish(app.world)
		app.notify("その行動は実行できません")
		return
	app.busy = true
	app._clear()
	if app.battle.s.result == "":
		app._save()
	await app._play_events(app.battle.events)
	app.world.sync()
	app.playback.finish(app.world)
	app.busy = false
	if app.battle.s.result:
		app._result()
		return
	if app.practice: app.practice.advance(app)
	app._replot()
	if app.battle.s.units[app.active].ap <= 0:
		var id = app.battle.next_ready(app.active)
		if id >= 0:
			app._select(id,false)
		else:
			await app._enemy_phase()
	app._update_hover(app.ui.mouse)

static func _enemy_phase(app):
	if app.page != "battle" or app.busy or app.battle.s.result:
		return
	app.busy = true
	app._clear()
	if app.battle.s.phase == 0:
		app.battle.end_turn()
	app._save()
	app.audio.cue("enemy")
	app.playback.begin(app.world,app.prefs)
	while app.battle.s.phase == 1 and app.battle.s.result == "":
		app.playback.remember(app.battle)
		app.battle.enemy_step()
		await app._play_events(app.battle.events)
		app.world.sync()
	app.playback.finish(app.world)
	app.busy = false
	if app.battle.s.result:
		app._result()
	else:
		app.active = maxi(0,app.battle.next_ready())
		app._replot()
		app.pad_index = 0
		app.echo_index = 0
		app.audio.cue("ready")
		app._save()
		if app.practice and not app.practice.free_play:
			app.practice.advance(app)
		else:
			app.notify("第 %d ターン　自軍フェーズ" % app.battle.s.round,1.5)
		app._update_hover(app.ui.mouse)
