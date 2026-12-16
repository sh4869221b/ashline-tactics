extends Node

# First boot checkpoint for the Linux build pipeline.
func _ready():
	var panel = ColorRect.new()
	panel.color = Color("111c22")
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var title = Label.new()
	title.text = "ASHLINE   /   灰潮線"
	title.add_theme_font_override("font", preload("res://art/HarborUI.ttf"))
	title.add_theme_font_size_override("font_size", 58)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(title)
	var args = OS.get_cmdline_user_args()
	if "--smoke" in args:
		await get_tree().process_frame
		print("ASHLINE_SMOKE_OK")
		get_tree().quit()
	elif "--capture" in args:
		await RenderingServer.frame_post_draw
		var path = OS.get_environment("ASHLINE_SCREEN_DIR")
		if get_viewport().get_texture().get_image().save_png(path.path_join("boot.png")) != OK:
			get_tree().quit(2)
			return
		print("ASHLINE_CAPTURE_OK")
		get_tree().quit()
