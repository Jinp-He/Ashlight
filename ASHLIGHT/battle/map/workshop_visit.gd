extends Control

const UPGRADE_COST := 50
const REFORGE_COST := 20
const LIMIT := 3
const COLORS := ["红","蓝","黄","绿"]
var state: Dictionary
var selected: CardData
var preview: RewardCandidate
var slot: Button
var upgrade: Button
var reforge: Button
var leave: Button
var notice: Label
var leaving := false

func _ready() -> void:
	state = MapSession.facilities.get(MapSession.current, {})
	MapSession.facilities[MapSession.current] = state
	var hud := preload("res://battle/map/MapHud.tscn").instantiate()
	add_child(hud)
	var title := Label.new()
	title.text = "工坊"
	title.position = Vector2(640,75)
	title.add_theme_font_size_override("font_size",36)
	add_child(title)
	slot = Button.new()
	slot.position = Vector2(650,160)
	slot.size = Vector2(300,430)
	slot.pressed.connect(_choose)
	add_child(slot)
	var actions := HBoxContainer.new()
	actions.position = Vector2(525,620)
	actions.add_theme_constant_override("separation", 24)
	add_child(actions)
	upgrade = Button.new()
	upgrade.pressed.connect(_operate.bind(true))
	actions.add_child(upgrade)
	reforge = Button.new()
	reforge.pressed.connect(_operate.bind(false))
	actions.add_child(reforge)
	leave = Button.new()
	leave.text = "离开"
	leave.pressed.connect(_leave)
	actions.add_child(leave)
	notice = Label.new()
	notice.position = Vector2(525,675)
	add_child(notice)
	_refresh()

func _refresh() -> void:
	var remaining := LIMIT - int(state.get("upgrades",0))
	upgrade.text = "强化 · 50 金币 · 剩余 %d 次" % remaining
	reforge.text = "重铸 · 20 金币"
	upgrade.disabled = leaving or selected == null or remaining <= 0 or MapSession.hud.gold < UPGRADE_COST
	reforge.disabled = leaving or selected == null or MapSession.hud.gold < REFORGE_COST
	leave.disabled = leaving
	slot.disabled = leaving
	slot.text = "点击选择卡牌" if selected == null else ""
	if is_instance_valid(preview):
		remove_child(preview)
		preview.queue_free()
	if selected == null: return
	preview = RewardCandidate.new()
	preview.card_data = selected
	preview.config = RewardConfig.new()
	preview.position = slot.position + slot.size * 0.5
	preview.scale = Vector2.ONE * 0.70
	add_child(preview)

func _choose() -> void:
	if leaving: return
	var dialog := ConfirmationDialog.new()
	dialog.title = "选择公共牌库里的单张原牌"
	dialog.ok_button_text = "放入卡槽"
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(460,420)
	var choices: Array[CardData] = []
	for card in RunProgress.cards:
		if card.id == "fatigue": continue
		var color: String = COLORS[clampi(card.uno_color,0,3)]
		list.add_item("%s  ·  %s%d  ·  #%s" % [card.display_name(),color,card.base_number,str(card.get_meta("original_id","")).get_slice(":",1)])
		choices.append(card)
	dialog.add_child(list)
	dialog.get_ok_button().disabled = true
	list.item_selected.connect(func(_index: int): dialog.get_ok_button().disabled = false)
	dialog.confirmed.connect(func():
		var picked := list.get_selected_items()
		if not picked.is_empty():
			selected = choices[picked[0]]
			_refresh()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _operate(is_upgrade: bool) -> void:
	if leaving or selected == null or not RunProgress.cards.has(selected): return
	var count := int(state.get("upgrades",0))
	if is_upgrade and count >= LIMIT: return
	var old_color := selected.uno_color
	var old_level := selected.upgrade_level
	if not is_upgrade and (old_color < 0 or old_color >= COLORS.size()): return
	var cost := UPGRADE_COST if is_upgrade else REFORGE_COST
	if not MapSession.hud.spend_gold(cost): return
	if is_upgrade:
		selected.upgrade_level += 1
		state.upgrades = count + 1
	else:
		selected.uno_color = (old_color + randi_range(1,3)) % COLORS.size()
	if RunSave.write_current():
		notice.text = "已强化：%s" % selected.display_name() if is_upgrade else "已重铸：%s → %s" % [COLORS[old_color],COLORS[selected.uno_color]]
	else:
		notice.text = RunSave.last_error
		selected.uno_color = old_color
		selected.upgrade_level = old_level
		state.upgrades = count
		MapSession.hud.add_gold(cost)
	_refresh()

func _leave() -> void:
	if leaving: return
	leaving = true
	_refresh()
	var wipe := await SceneWipe.cover(get_tree())
	if wipe == null:
		leaving = false
		_refresh()
		return
	state.visited = true
	MapSession.request_commit()
	wipe.return_to_map()
