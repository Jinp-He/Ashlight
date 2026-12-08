extends CenterContainer

const NAMES := {"Zhouzhou":"周周","Irene":"艾琳","Rocket":"火箭"}

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 620
	box.add_theme_constant_override("separation",18)
	add_child(box)
	var result := MapSession.final_result
	if not result.is_empty():
		_label(box,"第一章通关" if result.victory else "迷失于雾中",52)
		_label(box,str(result.place) + ("  ·  地图测试" if result.test else ""),24)
		_label(box,"最高连击",24)
		_label(box,"×%d" % int(result.combo) if int(result.combo) > 0 else "—",84)
		var party := HBoxContainer.new()
		party.alignment = BoxContainer.ALIGNMENT_CENTER
		party.add_theme_constant_override("separation",45)
		box.add_child(party)
		for role in result.levels:
			var column := VBoxContainer.new()
			party.add_child(column)
			var portrait_path := "res://assets/unit_portraits/Img_%s02.png" % role
			if ResourceLoader.exists(portrait_path):
				var portrait := TextureRect.new()
				portrait.texture = load(portrait_path)
				portrait.custom_minimum_size = Vector2(92,92)
				portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				column.add_child(portrait)
			_label(column,"%s  Lv.%d" % [NAMES.get(role,role),result.levels[role]],22)
		_label(box,"探索地块 %d   ·   最终牌库 %d 张   ·   获得饰品 %d 件" % [result.explored,result.deck,result.relics],23)
		var wins: Dictionary = result.wins
		_label(box,"普通战 %d   ·   精英战 %d   ·   Boss 战 %d" % [wins.normal,wins.elite,wins.boss],22)
		_label(box,"教学战 %d   ·   灰雾重战 %d" % [wins.teaching,wins.fog],20)
		if result.test: _label(box,"跳过战斗 %d" % wins.skipped,20)
	var leave := Button.new()
	leave.text = "返回主菜单"
	box.add_child(leave)
	leave.pressed.connect(func():
		leave.disabled = true
		var wipe := await SceneWipe.cover(get_tree())
		if wipe == null:
			leave.disabled = false
			return
		MapSession.active = false
		if get_tree().change_scene_to_file("res://battle/menu/StartMenu.tscn") == OK:
			wipe.reveal_after_change()
		else:
			leave.disabled = false
			wipe.reveal()
	)

func _label(parent: Control, value: String, font_size: int) -> void:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	parent.add_child(label)
