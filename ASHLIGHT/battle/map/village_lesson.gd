extends Control

const GUIDANCE_COST := 2
const STORY := "刚到村口，几个哇哇就踩着木桩，学起你们方才的架势。领头的抱着一把比自己还高的木剑，刚挥半圈，就被剑带得一屁股坐在地上。它爬起来，指指你们手里的牌，又笨拙地比划了一遍刚才那招。旁边几个哇哇也赶紧摆好姿势，眼巴巴地望着你们。"
var box: VBoxContainer
var feedback: Label
var busy := false
var exchange_pools := {}

func _ready() -> void:
	box = $Box
	var receipt: Dictionary = MapSession.facilities.get(MapSession.current, {})
	if receipt.get("relic","") == "练习木剑":
		_label("教学战胜利",36)
		_label("◇  练习木剑",32)
		_button("返回地图","",_return_to_map)
		return
	_label("学你一招",36)
	_label(STORY,22)
	for card in CardDatabase.new().get_all():
		var number := card.id.get_slice("_",1).to_int()
		if number not in range(11,21) or card.id != card.belong_to.to_lower()+"_"+str(number): continue
		var key := "%s:%d" % [card.belong_to,card.card_type]
		if not exchange_pools.has(key): exchange_pools[key] = []
		exchange_pools[key].append(card)
	_button("留一张牌作示范","移出1张可交换的牌，随机获得同角色、同类型、不同名的设计牌。",_choose.bind(false),"没有可交换的牌" if _targets(false).is_empty() else "")
	match RunProgress.majority_alignment("morality"):
		"善良":
			_button("放慢动作，再教一遍","消耗2格亮度，所选单张原牌强化＋1。",_choose.bind(true),"没有可强化的原牌" if _targets(true).is_empty() else "")
		"邪恶":
			_button("摆好架势，让它们接招","进入可能战败的教学战。将对手生命降到10点或以下，获得饰品「练习木剑」。",_start_battle)
		_:
			_button("队伍立场未达成多数","至少2名角色持有同一善恶倾向才可参与。",_return_to_map,"无多数倾向")
	_button("摆手拒绝","离开，无奖励。",_resolve.bind("leave",null))
	feedback = _label("",20)

func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	box.add_child(label)
	return label

func _button(title: String, detail: String, action: Callable, disabled_reason: String = "") -> void:
	var button := Button.new()
	button.text = title
	button.disabled = not disabled_reason.is_empty()
	button.pressed.connect(action)
	box.add_child(button)
	if not detail.is_empty(): _label(detail if disabled_reason.is_empty() else detail + "（" + disabled_reason + "）",20)

func _exchange_options(card: CardData) -> Array:
	var pool: Array = exchange_pools.get("%s:%d" % [card.belong_to,card.card_type],[])
	return pool.filter(func(candidate: CardData) -> bool:
		return candidate.id != card.id and candidate.card_name != card.card_name
	)

func _targets(guidance: bool) -> Array[CardData]:
	return RunProgress.cards.filter(func(card: CardData) -> bool:
		return card.id != "fatigue" and card.has_meta("original_id") and (guidance or not _exchange_options(card).is_empty())
	)

func _choose(guidance: bool) -> void:
	if busy: return
	var choices := _targets(guidance)
	var dialog := ConfirmationDialog.new()
	dialog.title = "选择要指导的原牌" if guidance else "选择要交换的原牌"
	dialog.ok_button_text = "确认消耗2格亮度" if guidance else "确认交换"
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(500,360)
	dialog.add_child(list)
	for card in choices:
		list.add_item("%s  ·  %s%d  ·  #%s" % [card.display_name(),["红","蓝","黄","绿"][card.uno_color],card.base_number,str(card.get_meta("original_id")).get_slice(":",1)])
	dialog.get_ok_button().disabled = true
	list.item_selected.connect(func(_index: int): dialog.get_ok_button().disabled = false)
	dialog.confirmed.connect(func():
		var chosen := list.get_selected_items()
		if not chosen.is_empty(): _resolve("guidance" if guidance else "exchange",choices[chosen[0]])
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _resolve(choice: String, card: CardData) -> void:
	if busy or MapSession.completed.has(MapSession.current): return
	if card != null and not _targets(choice == "guidance").has(card): return
	busy = true
	var wipe := await SceneWipe.cover(get_tree())
	if wipe == null:
		busy = false
		return
	var result := {"choice":choice}
	if choice == "exchange":
		var replacement: CardData = _exchange_options(card).pick_random()
		RunProgress.remove_original(str(card.get_meta("original_id")))
		RunProgress.add_original(replacement)
		result.gained_card = replacement.id
	elif choice == "guidance":
		MapSession.hud.consume_brightness(GUIDANCE_COST)
		card.upgrade_level += 1
		result.upgraded_card = card.get_meta("original_id")
	MapSession.finish_facility(result)
	wipe.return_to_map()

func _start_battle() -> void:
	if busy or MapSession.completed.has(MapSession.current): return
	if RunProgress.majority_alignment("morality") != "邪恶": return
	busy = true
	if MapSession.map_data.get("test_mode",false):
		var wipe := await SceneWipe.cover(get_tree())
		if wipe == null:
			busy = false
			return
		MapSession.finish_facility({"choice":"teaching_battle","relic":"练习木剑"})
		get_tree().change_scene_to_file("res://battle/map/VillageLesson.tscn")
		wipe.reveal_after_change()
		return
	MapSession.begin_encounter(1)
	RunProgress.battle.village_lesson = true
	if not await BattlePreparation.enter(self):
		MapSession.in_battle = false
		busy = false
		feedback.text = "教学战打开失败，请重试。"

func _return_to_map() -> void:
	if busy: return
	busy = true
	var wipe := await SceneWipe.cover(get_tree())
	if wipe == null:
		busy = false
		return
	wipe.return_to_map()
