extends RefCounted

# Save slots and archive compatibility.
# Main owns the session state and node lifetime.

static func _save(app):
	if app.practice:
		return true
	if app.campaign.is_empty():
		return false
	var state = app.battle.s if app.page == "battle" and app.battle and app.battle.s.result != "win" else {}
	if not app.archive.save(app.campaign,state):
		app.notify(app.archive.notice,7.0)
		return false
	return true

# Slot 01 keeps the first release's filename. Test profiles always use
# their own prefix, also when going through the slot chooser.
static func _book(app,index):
	return app.Book.new(app.profile_root+("" if index==0 else "-%d" % (index+1)))

static func _view_profiles(app):
	app.profile_list.clear()
	for i in app.PROFILE_COUNT:
		var book = app._book(i)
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
		app.profile_list.append(entry)
	app.modal = "profiles"

static func _select_profile(app,index,copy_current):
	if index<0 or index>=app.PROFILE_COUNT or app.page!="title" or app.modal!="profiles":
		return
	var dest = app._book(index)
	if copy_current:
		var source = app.archive.read_save()
		# Include partial and recoverable records even if the dialog was
		# opened before a file was created.
		if dest.present() or source.is_empty():
			app._view_profiles()
			app.notify("空きの記録を選んでください")
			return
		if not dest.save(source.campaign,source.battle):
			app.notify(dest.notice,6.0)
			return
	app.archive = dest
	app.prefs.profile = index
	app._store_prefs()
	app.saved = app.archive.read_save()
	app.modal = ""
	if app.archive.notice:
		app.notify(app.archive.notice,8.0)
	elif copy_current:
		app.notify("記録 %02d に複製しました。この記録で再開します。" % (index+1))
	else:
		app.notify("記録 %02d を選択しました" % (index+1))

static func _new_campaign(app,level):
	if app.page!="title" or level not in [0,1,2]:
		return
	var fresh = app.Campaign.create(9137 if app.testing else randi_range(100,1000000),level)
	# Remain on the title if the first save fails. Preserve the previous
	# campaign as a backup until the player's next change.
	if not app.archive.save(fresh):
		app.notify(app.archive.notice,7.0)
		app.modal = ""
		return
	app.slot = 0
	app.campaign = fresh
	app._base(false)
