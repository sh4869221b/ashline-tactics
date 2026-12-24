extends RefCounted

# Title, base, deployment and result transitions.
# Main owns the session state and node lifetime.

static func _start_practice(app):
	app.practice = preload("res://view/practice.gd").new()
	app.campaign = app.Campaign.create()
	app.slot = 0
	app.toast_time = 0.0
	app._deploy()

static func _title(app):
	app.practice = null
	app.page = "title"
	app.modal = ""
	app.busy = false
	app.battle = null
	app.campaign = {}
	app.saved = app.archive.read_save()
	var example = app.Mission.new().start(app.Campaign.create())
	app._build_world(example)
	app.world.portrait()
	if app.archive.notice:
		app.notify(app.archive.notice,8.0)

static func _base(app,write_save = true):
	app.page = "base"
	app.modal = ""
	app.battle = null
	app.busy = false
	app.member = app.campaign.squad[app.slot]
	if app.world.mode == "portrait" or app.world.battle.s.stage != app.campaign.stage:
		app._build_world(app.Mission.new().start(app.campaign))
	app.world.home()
	app.world.target_zoom = 25
	app.world.target_yaw = -0.42
	app.world.snap()
	if write_save:
		app._save()

static func _deploy(app,resume = {}):
	app.page = "battle"
	app.modal = ""
	app.busy = false
	app.battle = app.Mission.new().start(app.campaign) if resume.is_empty() else app.Mission.new().restore(resume)
	app._build_world(app.battle)
	app.active = maxi(0,app.battle.next_ready())
	app.pad_index = 0
	app.echo_index = 0
	app.log_open = false
	app.route_on = false
	app.course = {}
	app.grid = true
	app.dragging = false
	app._clear()
	app.float_label = ""
	app._save()
	if app.battle.s.result:
		app._result()
	elif app.battle.s.phase == 1:
		app._enemy_phase()
	else:
		app.audio.cue("enter")
		if not app.practice: app.notify(app.Data.OPS[app.battle.s.stage].order,3.6)

static func _result(app):
	if app.practice:
		app.busy = false
		app.modal = "drill_over"
		app.audio.cue("win" if app.battle.s.result=="win" else "loss")
		return
	app.page = "result"
	app.busy = false
	app._clear()
	if app.battle.s.result == "win":
		app.rewards = app.Campaign.resolve(app.campaign,app.battle.s)
		app.audio.cue("win")
	else:
		app.rewards = []
		app.audio.cue("loss")
	app._save()

static func _pick_member(app,id):
	if id<0 or id>=app.campaign.roster.size():
		return
	app.member = id
	var position = app.campaign.squad.find(app.member)
	if position>=0:
		app.slot = position
	if app.showcase:
		app.showcase.display(app)
