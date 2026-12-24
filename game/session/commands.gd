extends RefCounted

# Translate interface commands into session operations.
# Main owns the session state and node lifetime.

static func _back(app):
	app.rotating_suit = false
	if app.practice and app.modal in ["trained","drill_over"]:
		app._title()
		return
	if app.modal=="promote" and app.showcase:
		app.modal = "growth"
		return
	if app.showcase:
		app.showcase.queue_free()
		app.showcase = null
	app.modal = ""

static func choose(app,key):
	if not key:
		return
	app.audio.cue("click")
	if (key=="drill" and app.page=="title") or (key=="practice_restart" and app.practice):
		app._start_practice()
		return
	if app.practice:
		match key:
			"practice_hint":
				app.practice.preview(app)
				return
			"drill_exit":
				app._title()
				return
			"practice_free":
				if app.modal=="trained":
					app.modal = ""
					app.practice.free_play = true
					app._clear()
				return
			"end":
				if not app.practice.end_allowed():
					app.notify("基本演習の手順を確認してください。H で指示を選択できます。")
					return
	if app.modal=="guide":
		if key.begins_with("manual_"):
			app.manual.input(key)
			return
		if key=="lookup_member" and app.page=="base":
			app.modal = ""
			app.choose("growth")
			return
	if key == "close":
		app._back()
		return
	if key == "confirm":
		var was = app.modal
		app.modal = ""
		match was:
			"end": app._enemy_phase()
			"leave":
				if app._save(): app._title()
			"quit": app.exit_game()
			"replace": app._new_campaign(app.pending_level)
			"repeat","deploy": app._deploy()
			"charge": app._execute(true)
			"promote":
				if app.Campaign.promote(app.campaign,app.member,app.choice):
					if app._save():
						app.notify(app.campaign.roster[app.member].name+"　昇進しました")
						app.audio.cue("win")
						if app.showcase: app.showcase.display(app)
					else:
						app.campaign.roster[app.member].perks.pop_back()
				if app.showcase:
					app.modal = "growth"
		return
	if app.page=="title":
		if key=="profiles":
			app._view_profiles()
			return
		if key.begins_with("record_") or key.begins_with("copy_"):
			app._select_profile(key.get_slice("_",1).to_int(),key.begins_with("copy_"))
			return
	if key in ["guide","settings","pause","new","quit","leave","repeat"]:
		app.modal = key
		return
	if key in ["score","ambient","vol_down","vol_up","speed","shadows","weather","follow","window"]:
		match key:
			"ambient": app.prefs.ambient = not app.prefs.ambient
			"score": app.prefs.score = not app.prefs.score
			"vol_down": app.prefs.volume = maxf(0.0,app.prefs.volume-0.1)
			"vol_up": app.prefs.volume = minf(1.0,app.prefs.volume+0.1)
			"speed": app.prefs.speed = (app.prefs.speed+1)%3
			"shadows": app.prefs.shadows = not app.prefs.shadows
			"weather": app.prefs.weather = not app.prefs.weather
			"follow": app.prefs.follow = not app.prefs.follow
			"window":
				var current = DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if current == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		app._store_prefs()
		return
	if key.begins_with("difficulty_"):
		if app.page!="title" or app.modal!="new": return
		app.pending_level = key.get_slice("_",1).to_int()
		if app.archive.present():
			app.modal = "replace"
		else:
			app._new_campaign(app.pending_level)
	elif key == "resume":
		app.saved = app.archive.read_save()
		if not app.saved.is_empty():
			app.campaign = app.saved.campaign
			app.slot = 0
			if app.saved.battle.is_empty():
				app._base()
			else:
				app._deploy(app.saved.battle)
	elif key == "home":
		if app._save():
			app._title()
	elif key == "base":
		app._base()
	elif key == "swap":
		if app.Campaign.switch_member(app.campaign,app.slot,app.member):
			app._save()
	elif key.begins_with("person_"):
		app._pick_member(key.get_slice("_",1).to_int())
	elif key=="growth" and app.page=="base" and not app.modal:
		app.showcase = preload("res://view/showcase.gd").new()
		app.add_child(app.showcase)
		app.showcase.setup(app)
		app.modal = "growth"
	elif key in ["next_member","prev_member"] and app.modal=="growth":
		app._pick_member(posmod(app.member+(1 if key=="next_member" else -1),app.campaign.roster.size()))
	elif key in ["spin_left","spin_right"] and app.modal=="growth":
		app.showcase.spin(PI/4 if key=="spin_left" else -PI/4)
	elif key.begins_with("promote_") and app.page=="base" and app.modal in ["","growth"]:
		if not app.Data.ready_for_promotion(app.campaign.roster[app.member]):
			return
		app.choice = key.get_slice("_",1).to_int()
		app.modal = "promote"
	elif key in ["prev_op","next_op"] and app.campaign.completed:
		app.campaign.stage = posmod(app.campaign.stage+(1 if key=="next_op" else -1),app.Data.OPS.size())
		app._base()
	elif key == "deploy":
		for id in app.campaign.squad:
			if app.Data.ready_for_promotion(app.campaign.roster[id]):
				app.modal = "deploy"
				return
		app._deploy()
	elif key == "retry":
		app._deploy()
	elif app.page == "battle" and not app.busy:
		if key.begins_with("unit_"):
			var n = key.get_slice("_",1).to_int()
			app._select(n,n==app.active)
		elif key in ["aim_prev","aim_next"]:
			app._cycle_target(1 if key=="aim_next" else -1)
		elif key.begins_with("act_"):
			app._choose_action(key.get_slice("_",1))
		elif key == "echo":
			var sources = app.battle.echo_sources()
			if not sources.is_empty():
				var source = sources[app.echo_index%sources.size()]
				app.world.center_on(source.echo)
				app.world.target_zoom = minf(app.world.target_zoom,21.0)
				app.echo_index += 1
				app.notify("反響波　　範囲外へ移動、全遮蔽、防御、または発生源に共鳴タグ",3.7)
		elif key == "incoming":
			var pads = app.battle.incoming()
			if not pads.is_empty():
				var pad = pads[app.pad_index%pads.size()]
				app.world.center_on(pad.pos)
				app.world.target_zoom = minf(app.world.target_zoom,23.0)
				app.pad_index += 1
				app.notify("次の増援　" + app.Data.FOES[pad.role].name + "　／　入口を占めると阻止",2.5)
		elif key == "route":
			app.route_on = not app.route_on
			app._replot()
			if app.route_on:
				if app.course.is_empty():
					app.notify("目標までの通路なし。破砕できる遮蔽を確認してください")
				else:
					app.notify("青線は目標までの経路。実線は最初の移動、点線はその先です。",3.4)
		elif key == "inspect":
			app._toggle_view()
		elif key == "cut":
			app.world.set_cut(not app.world.cover_cut)
		elif key == "execute":
			app._execute()
		elif key == "end":
			if app.battle.next_ready() >= 0:
				app.modal = "end"
			else:
				app._enemy_phase()
