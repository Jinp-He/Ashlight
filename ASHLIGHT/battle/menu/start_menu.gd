extends Control
const Generator = preload("res://battle/map/chapter_generator.gd")
var seed_input: LineEdit
var test_mode: CheckButton
var test_levels: Dictionary = {}
var message: Label
var continue_button: Button
var busy: bool = false
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background:=ColorRect.new();background.color=Color("172022");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
	var box:=VBoxContainer.new();box.position=Vector2(560,125);box.size=Vector2(480,400);box.add_theme_constant_override("separation",20);add_child(box)
	var title:=Label.new();title.text="Ashlight";title.add_theme_font_size_override("font_size",40);box.add_child(title)
	seed_input = LineEdit.new()
	seed_input.placeholder_text = "输入第一章地图分享码"
	box.add_child(seed_input)
	test_mode = CheckButton.new()
	test_mode.text = "地图测试模式（独立存档）"
	box.add_child(test_mode)
	var levels := HBoxContainer.new()
	box.add_child(levels)
	levels.hide()
	for role in ["Zhouzhou","Irene","Rocket"]:
		var level := SpinBox.new()
		level.min_value = 1
		level.max_value = 99
		level.prefix = role + " "
		levels.add_child(level)
		test_levels[role] = level
	var new_button := Button.new()
	new_button.text = "随机地图"
	box.add_child(new_button)
	new_button.pressed.connect(func(): _new_game(Generator.share(randi_range(0,2147483647))))
	var seeded_button := Button.new()
	seeded_button.text = "用分享码开始"
	box.add_child(seeded_button)
	seeded_button.pressed.connect(func(): _new_game(seed_input.text))
	continue_button=Button.new();continue_button.text="继续游戏";box.add_child(continue_button);continue_button.pressed.connect(_continue_game)
	var exit_button:=Button.new();exit_button.text="退出游戏";box.add_child(exit_button);exit_button.pressed.connect(func()->void:get_tree().quit())
	message=Label.new();message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(message)
	test_mode.toggled.connect(func(enabled: bool):
		levels.visible = enabled
		_select_save()
	)
	_select_save()

func _select_save() -> void:
	RunSave.path = "user://map_test_save.json" if test_mode.button_pressed else "user://run_save.json"
	var data := RunSave.read_data()
	var ended: bool = not data.get("final_result",{}).is_empty()
	continue_button.disabled = data.is_empty() or ended
	message.text = "本局已结束" if ended else RunSave.last_error

func _new_game(code: String) -> void:
	if busy:return
	var generated := Generator.generate(code)
	if generated.has("error"):
		message.text = generated.error
		return
	if FileAccess.file_exists(RunSave.path):
		busy=true
		var dialog:=ConfirmationDialog.new()
		dialog.dialog_text="开始新游戏将覆盖当前模式的上一局进度。"
		add_child(dialog)
		dialog.confirmed.connect(func()->void:
			busy=false
			dialog.queue_free()
			_start_new(generated)
		)
		dialog.canceled.connect(func()->void:busy=false;dialog.queue_free())
		dialog.popup_centered()
	else: _start_new(generated)

func _start_new(generated: Dictionary) -> void:
	if busy:return
	busy=true
	RunProgress.reset_run()
	MapSession.reset_run()
	RunProgress.initialize_originals()
	MapSession.map_data = generated
	MapSession.map_data.test_mode = test_mode.button_pressed
	if test_mode.button_pressed:
		MapSession.hud.add_gold(9999)
		for role in test_levels:
			RunProgress.roles[role].level = int(test_levels[role].value)
	MapSession.needs_commit=true
	await _open_map()
func _continue_game() -> void:
	if busy:return
	var data:=RunSave.read_data()
	if not data.get("final_result",{}).is_empty():
		message.text = "本局已结束"
		return
	if data.is_empty() or not RunSave.restore(data):message.text=RunSave.last_error;return
	busy=true
	await _open_map()
func _open_map() -> void:
	var wipe:=await SceneWipe.cover(get_tree())
	if wipe==null:busy=false;return
	wipe.reveal_after_change()
	var error:int=get_tree().change_scene_to_file("res://battle/map/MapPreview.tscn")
	if error!=OK:
		message.text="无法进入地图，请检查场景资源。";busy=false;wipe.reveal()
