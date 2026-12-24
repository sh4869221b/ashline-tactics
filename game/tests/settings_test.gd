extends RefCounted

const DisplaySettings = preload("res://session/display_settings.gd")

static func run(suite):
	var path = "user://qa-settings-%d.cfg" % OS.get_process_id()
	var defaults = {"volume":0.7,"score":true,"ambient":true,"shadows":true,"weather":true,"follow":true,"speed":0,"profile":0}
	var selected = {"volume":0.2,"score":false,"ambient":false,"shadows":false,"weather":false,"follow":false,"speed":2,"profile":1}
	suite.verify(DisplaySettings.read_preferences(path,defaults,3)==defaults,"missing settings use defaults")
	suite.verify(DisplaySettings.write_preferences(path,selected)==OK,"settings write succeeds")
	suite.verify(DisplaySettings.read_preferences(path,defaults,3)==selected,"settings restored after fresh load")
	var invalid = selected.duplicate()
	invalid.volume = 4.0
	invalid.speed = 17
	invalid.profile = -5
	invalid.weather = "false"
	suite.verify(DisplaySettings.write_preferences(path,invalid)==OK,"invalid fixture written")
	var checked = DisplaySettings.read_preferences(path,defaults,3)
	suite.verify(checked.volume==1.0 and checked.speed==2 and checked.profile==0,"out of range settings clamped")
	suite.verify(checked.weather==defaults.weather and checked.shadows==selected.shadows,"wrong types fall back independently")
	DirAccess.remove_absolute(path)
