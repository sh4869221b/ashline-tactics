extends RefCounted

# Preferences, renderer and observation camera.
# Main owns the session state and node lifetime.

static func _apply_upscaling(app):
	var preset = OS.get_environment("ASHLINE_FSR2").strip_edges()
	if preset in ["","off"]:
		return
	var scales = {"quality":0.667,"balanced":0.588,"performance":0.5}
	if not scales.has(preset):
		app.notify("FSR2：プリセット名が不明です。無効で起動しました。",6.0)
		return
	if RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":
		app.notify("FSR2：Vulkanを利用できないため無効です。",6.0)
		return
	var vp = app.get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = scales[preset]
	app.notify("FSR2：" + {"quality":"画質","balanced":"バランス","performance":"性能"}[preset],6.0)

static func _apply_hdr(app):
	if OS.get_environment("ASHLINE_HDR")!="1":
		return
	if DisplayServer.get_name().to_lower()!="wayland" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":
		app.hdr_status = "blocked"
		app.notify("HDR：ネイティブ Wayland と Vulkan が必要です。SDR で表示します。",7.0)
		return
	var window = app.get_window()
	app.hdr_status = "requested"
	window.output_max_linear_value_changed.connect(app._hdr_range_changed)
	window.hdr_output_requested = true
	if not window.hdr_output_requested:
		app.hdr_status = "fallback"
		app.notify("HDR：画面がHDR出力を受け付けないためSDRで表示します。",7.0)
		return
	app._hdr_range_changed(window.get_output_max_linear_value())
	if app.hdr_status=="requested":
		app.notify("HDR を要求しました。表示機器の HDR 出力は未確認です。",7.0)

static func _hdr_range_changed(app,maximum):
	var previous = app.hdr_status
	app.hdr_headroom = maximum
	app.hdr_status = "headroom" if maximum>1.001 else "requested"
	app._apply_scene_tonemap()
	if app.hdr_status!=previous:
		app.notify("HDR 出力を確認しました。" if app.hdr_status=="headroom" else "HDR 出力範囲を確認できません。",7.0)

static func _apply_scene_tonemap(app):
	if app.world and app.world.env:
		app.world.env.tonemap_mode = Environment.TONE_MAPPER_AGX if app.hdr_headroom>1.001 else Environment.TONE_MAPPER_ACES

static func read_preferences(path, defaults, profile_count):
	var prefs = defaults.duplicate()
	var config = ConfigFile.new()
	if FileAccess.file_exists(path) and config.load(path) == OK:
		for k in prefs:
			var v = config.get_value("play",k,prefs[k])
			if typeof(v) == typeof(prefs[k]):
				prefs[k] = v
	prefs.speed = clampi(prefs.speed,0,2)
	prefs.profile = clampi(prefs.profile,0,profile_count-1)
	prefs.volume = clampf(prefs.volume,0,1)
	return prefs

static func write_preferences(path, prefs):
	var config = ConfigFile.new()
	for k in prefs:
		config.set_value("play",k,prefs[k])
	return config.save(path)

static func _load_prefs(app):
	app.prefs = read_preferences("user://settings.cfg",app.prefs,app.PROFILE_COUNT)

static func _store_prefs(app):
	app.audio.set_mix(app.prefs.volume,app.prefs.score,app.prefs.ambient)
	if app.world:
		app.world.sun.shadow_enabled = app.prefs.shadows
		app.world.atmosphere.visible = app.prefs.weather
	if app.testing:
		return
	if write_preferences("user://settings.cfg",app.prefs) != OK:
		app.notify("設定を保存できません")

# Observation mode uses the actual board and rigs. Keep pending commands and
# every tactical camera setting intact, including the lowered-wall switch.
static func _view_model(app,id):
	if id < 0 or id >= 4 or not app.world.rigs.has(id): return
	var actor = app.world.rigs[id]
	app.world.target_focus = actor.position+Vector3.UP*(0.77 if actor.at_cover else 0.99)
	app.world.target_yaw = actor.facing+PI-0.52
	app.world.pitch = deg_to_rad(19)
	app.world.target_zoom = 3.05
	app.world.snap()

static func _toggle_view(app):
	app.dragging = false
	if app.view_backup.is_empty():
		app.view_backup = {"focus":app.world.target_focus,"zoom":app.world.target_zoom,"yaw":app.world.target_yaw,
			"pitch":app.world.pitch,"cut":app.world.cover_cut}
		app.ui.hide()
		app.world.set_cut(false)
		app._view_model(app.active)
	else:
		app.world.target_focus = app.view_backup.focus
		app.world.target_zoom = app.view_backup.zoom
		app.world.target_yaw = app.view_backup.yaw
		app.world.pitch = app.view_backup.pitch
		app.world.set_cut(app.view_backup.cut)
		app.view_backup.clear()
		app.world.snap()
		app.ui.show()
