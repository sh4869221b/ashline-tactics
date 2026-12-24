extends RefCounted

# Playback of settled battle events.
# Main owns the session state and node lifetime.

static func _play_events(app,list):
	var pace = [1.0,0.47,0.0][app.prefs.speed]
	if pace == 0.0 or app.playback.skipped:
		return
	if app.ui.visible and app.playback.frame(app.world,list,app.ui.size):
		app.playback.headline = ""
		await app.get_tree().create_timer(0.236+0.081*pace).timeout
	for event in list:
		if app.playback.skipped: return
		app.playback.cue(event,app.battle)
		var rig = app.world.rigs.get(event.id)
		var tint = app.Desk.MINT if event.id < 4 else app.Desk.RED
		var dest = app.world.location(event.pos) if event.has("pos") else Vector3.ZERO
		match event.type:
			"move":
				var points = [app.world.location(event.start)]
				var ground = [app.battle.s.cells[event.start].kind]
				for cell in event.path:
					points.append(app.world.location(cell))
					ground.append(app.battle.s.cells[cell].kind)
				var path = preload("res://view/travel.gd").new()
				path.build(points,event.silent,rig.team==1,rig.rotation.y,ground)
				var tween = app.create_tween()
				app.playback.motion_tween = tween
				tween.tween_method(rig.advance.bind(path,app.audio),0.0,path.seconds,path.seconds*pace)
				await tween.finished
				app.playback.motion_tween = null
				rig.finish_step()
			"fire":
				rig.look_at_world(dest)
				rig.windup = 1.0
				await app.get_tree().create_timer(0.12*pace).timeout
				app.audio.cue_at("fire",app.world.cam,rig.position)
				var impact = dest+Vector3.UP*(1.02 if event.hit else 2.6)
				app.fx.ray(rig.position+Vector3.UP*1.24,impact,tint,0.16*pace)
				if not event.hit:
					await app._word("回避",event.pos,app.Desk.WHITE,0.32*pace)
				else:
					await app.get_tree().create_timer(0.12*pace).timeout
			"burst":
				rig.look_at_world(dest)
				rig.windup = 1.0
				app.fx.lob(rig.position+Vector3.UP*1.34,dest+Vector3.UP*0.6,app.Desk.GOLD,0.475*pace)
				await app.get_tree().create_timer(0.476*pace).timeout
				app.audio.cue_at("burst",app.world.cam,dest)
				app.fx.flash(dest+Vector3.UP*1.65,app.Desk.GOLD,8.7,0.51*pace,7.0)
				app.fx.ripple(dest,app.Desk.GOLD,3.45,0.33*pace)
				for k in event.broken:
					app.world._fixture(k)
					app.fx.shatter(app.world.location(k),dest,app.battle.s.cells[k].former,pace)
				if event.broken.is_empty():
					app.fx.shatter(dest,dest,"",pace)
				await app.get_tree().create_timer(0.28*pace).timeout
			"hurt":
				rig.impact = 1.0
				rig.disabled = event.down
				app.audio.cue_at("hit",app.world.cam,dest)
				var label = "−%d" % event.amount
				if event.down: label += "　停止"
				if event.shield and not event.amount: label = "障壁"
				await app._word(label,event.pos,app.Desk.RED if event.amount else app.Desk.MINT,0.36*pace)
			"support":
				app.audio.cue_at("support",app.world.cam,dest)
				app.fx.ripple(dest,app.Desk.MINT,2.41,0.39*pace)
				app.fx.flash(dest+Vector3.UP*1.05,app.Desk.MINT,3.65,0.54*pace)
				await app._word(event.label,event.pos,app.Desk.MINT,0.39*pace)
			"telegraph":
				app.audio.cue_at("echo",app.world.cam,dest)
				app.fx.ripple(dest,app.Desk.WAVE,2.45,0.46*pace)
				await app._word(event.label,event.pos,app.Desk.WAVE,0.42*pace)
			"echo":
				if event.muted:
					await app._word("反響波を解除",event.pos,app.Desk.MINT,0.43*pace)
				else:
					app.audio.cue_at("echo",app.world.cam,dest)
					app.fx.flash(dest+Vector3.UP,app.Desk.WAVE,4.8,0.47*pace,2.35)
					app.fx.ripple(dest,app.Desk.WAVE,event.radius,0.42*pace)
					await app._word("反響波",event.pos,app.Desk.WAVE,0.41*pace)
			"arrival":
				if not app.world.rigs.has(event.id):
					app.world._actor(app.battle.s.units[event.id])
				app.fx.ripple(dest,app.Desk.RED,1.42,0.36*pace)
				await app._word(event.label,event.pos,tint,0.46*pace)
			"stance":
				await app._word(event.label,event.pos,tint,0.24*pace)

static func _word(app,label,pos,color,duration):
	app.float_label = label
	app.float_pos = pos
	app.float_color = color
	await app.get_tree().create_timer(duration).timeout
	app.float_label = ""
