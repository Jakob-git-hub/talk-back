extends CanvasLayer

const GAME_THEME = preload("res://game_theme.tres")
const Minimap = preload("res://minimap.gd")

var game: Node3D
var root: Control
var subtitle_panel: PanelContainer
var subtitle: RichTextLabel
var subtitle_time := 0.0
var target_panel: PanelContainer
var target_label: Label
var mood: ProgressBar
var health: Label
var heat: Label
var action: Label
var toast: Label
var toast_time := 0.0
var minimap: Control
var overlay: ColorRect
var menu_title: Label
var play_button: Button
var graphics: OptionButton
var is_start := true
var menu_open := false
var settings := ConfigFile.new()


func setup(owner_game: Node3D) -> void:
	game = owner_game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = GAME_THEME
	add_child(root)
	_build_hud()
	_build_menu()
	_load_settings()
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script"):
		open_menu(true)


func _process(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	if subtitle_time > 0.0:
		subtitle_time -= delta
		subtitle_panel.visible = subtitle_time > 0.0
	if toast_time > 0.0:
		toast_time -= delta
		toast.visible = toast_time > 0.0
	var target: CharacterBody3D = game.target_in_front(4.0)
	target_panel.visible = target != null and not menu_open
	action.visible = not menu_open
	if target:
		if target.is_in_group("officers"):
			target_label.text = "OFFICER %s" % target.first_name.to_upper()
			mood.value = game.police.heat * 20
		else:
			target_label.text = "%s  /  %s" % [target.first_name.to_upper(), target.temper.to_upper()]
			mood.value = minf(target.anger * 20, 100)
	var seat: Node3D = game.nearest_seat(game.player, 3.0)
	if is_instance_valid(game.player.sitting_seat):
		action.text = "[G]  STAND"
	elif seat:
		action.text = "[G]  SIT"
	elif target:
		action.text = "[E]  TALK     [Q]  INSULT"
	else:
		action.text = ""
	health.visible = not menu_open and (game.player.health < 100 or game.police.heat > 0)
	health.text = "HEALTH  %d" % game.player.health
	heat.visible = not menu_open and game.police.heat > 0
	heat.text = "HEAT  " + "● ".repeat(game.police.heat)
	minimap.visible = not menu_open and game.police.heat > 0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if menu_open:
				close_menu()
			else:
				open_menu(false)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F12 and not menu_open:
			_screenshot()
			get_viewport().set_input_as_handled()


func say(speaker: String, text: String) -> void:
	subtitle.text = "[center][color=#f6c88c]%s[/color]  %s[/center]" % [speaker, text]
	subtitle_panel.visible = true
	subtitle_time = 4.0


func open_menu(start: bool) -> void:
	is_start = start
	menu_open = true
	menu_title.text = "TALK BACK" if start else "PAUSED"
	play_button.text = "START" if start else "RESUME"
	overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func close_menu() -> void:
	menu_open = false
	is_start = false
	overlay.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_hud() -> void:
	target_panel = PanelContainer.new()
	target_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	target_panel.position = Vector2(-295, 26)
	target_panel.custom_minimum_size = Vector2(265, 70)
	root.add_child(target_panel)
	var target_content := VBoxContainer.new()
	target_panel.add_child(target_content)
	target_label = Label.new()
	target_content.add_child(target_label)
	mood = ProgressBar.new()
	mood.custom_minimum_size = Vector2(220, 8)
	mood.show_percentage = false
	target_content.add_child(mood)
	health = Label.new()
	health.position = Vector2(28, 28)
	root.add_child(health)
	heat = Label.new()
	heat.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	heat.position = Vector2(-295, 110)
	heat.add_theme_color_override("font_color", Color(1, 0.72, 0.48))
	heat.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	heat.add_theme_constant_override("shadow_offset_x", 2)
	heat.add_theme_constant_override("shadow_offset_y", 2)
	heat.add_theme_constant_override("outline_size", 3)
	heat.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.08, 0.95))
	root.add_child(heat)
	action = Label.new()
	action.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action.position = Vector2(-230, -125)
	action.size = Vector2(460, 28)
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(action)
	subtitle_panel = PanelContainer.new()
	subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_panel.position = Vector2(-410, -83)
	subtitle_panel.size = Vector2(820, 55)
	subtitle_panel.visible = false
	root.add_child(subtitle_panel)
	subtitle = RichTextLabel.new()
	subtitle.bbcode_enabled = true
	subtitle.fit_content = true
	subtitle.scroll_active = false
	subtitle.custom_minimum_size = Vector2(790, 26)
	subtitle_panel.add_child(subtitle)
	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toast.position = Vector2(24, -45)
	toast.visible = false
	root.add_child(toast)
	minimap = Minimap.new()
	minimap.game = game
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.position = Vector2(26, -176)
	minimap.size = Vector2(140, 140)
	minimap.visible = false
	root.add_child(minimap)


func _build_menu() -> void:
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.025, 0.045, 0.05, 0.78)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	root.add_child(overlay)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-260, -300)
	panel.size = Vector2(520, 600)
	overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	panel.add_child(column)
	menu_title = Label.new()
	menu_title.add_theme_font_size_override("font_size", 32)
	column.add_child(menu_title)
	var introduction := Label.new()
	introduction.text = "THE BLOCK IS LISTENING"
	introduction.add_theme_color_override("font_color", Color(0.93, 0.71, 0.48))
	column.add_child(introduction)
	play_button = Button.new()
	play_button.pressed.connect(close_menu)
	column.add_child(play_button)
	var controls := Label.new()
	controls.text = "WASD  Move    Shift  Sprint    Space  Jump\nCtrl  Dodge    LMB  Punch / hold to charge\nRMB  Block    Q  Insult    E  Talk\nG  Sit / stand    F  Leave seat    H  Change shirt\nF3  Debug    F12  Screenshot    Esc  Pause"
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(controls)
	var volume := HSlider.new()
	volume.name = "Volume"
	volume.min_value = 0
	volume.max_value = 1
	volume.step = 0.05
	volume.value_changed.connect(_volume_changed)
	_add_setting(column, "VOLUME", volume)
	var sensitivity := HSlider.new()
	sensitivity.name = "Sensitivity"
	sensitivity.min_value = 0.001
	sensitivity.max_value = 0.006
	sensitivity.step = 0.00025
	sensitivity.value_changed.connect(_sensitivity_changed)
	_add_setting(column, "MOUSE SENSITIVITY", sensitivity)
	graphics = OptionButton.new()
	for value in ["Low", "Balanced", "High"]:
		graphics.add_item(value)
	graphics.item_selected.connect(_graphics_changed)
	_add_setting(column, "GRAPHICS", graphics)


func _add_setting(parent: VBoxContainer, title: String, control: Control) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 14)
	parent.add_child(label)
	parent.add_child(control)


func _load_settings() -> void:
	settings.load("user://settings.cfg")
	var volume: HSlider = overlay.find_child("Volume", true, false)
	volume.value = float(settings.get_value("audio", "volume", 0.8))
	var sensitivity: HSlider = overlay.find_child("Sensitivity", true, false)
	sensitivity.value = float(settings.get_value("controls", "sensitivity", 0.003))
	graphics.select(int(settings.get_value("graphics", "quality", 2)))
	_volume_changed(volume.value)
	_sensitivity_changed(sensitivity.value)
	_graphics_changed(graphics.selected)


func _save_settings() -> void:
	var error := settings.save("user://settings.cfg")
	if error != OK:
		push_error("Could not save settings: %s" % error)


func _volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))
	AudioServer.set_bus_mute(0, value <= 0.0)
	settings.set_value("audio", "volume", value)
	_save_settings()


func _sensitivity_changed(value: float) -> void:
	game.mouse_sensitivity = value
	settings.set_value("controls", "sensitivity", value)
	_save_settings()


func _graphics_changed(value: int) -> void:
	game.world_environment.environment.ssao_enabled = value > 0
	game.world_environment.environment.glow_enabled = value > 0
	get_viewport().msaa_3d = Viewport.MSAA_4X if value == 2 else (Viewport.MSAA_2X if value == 1 else Viewport.MSAA_DISABLED)
	settings.set_value("graphics", "quality", value)
	_save_settings()


func _screenshot() -> void:
	await RenderingServer.frame_post_draw
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := OS.get_user_data_dir().path_join("talk-back-" + stamp + ".png")
	var error := get_viewport().get_texture().get_image().save_png(path)
	toast.text = "Saved: " + path if error == OK else "Screenshot failed: %s" % error
	toast.visible = true
	toast_time = 2.0
