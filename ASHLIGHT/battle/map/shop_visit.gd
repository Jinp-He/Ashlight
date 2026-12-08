extends Control

const PRICES := [40,65,100]
const REMOVE_PRICES := [40,55,70]
const STOCK_SIZE := 6
var config := RewardConfig.new()
var state: Dictionary
var layout: VBoxContainer
var feedback := ""
var leaving := false

func _ready() -> void:
	var hud := preload("res://battle/map/MapHud.tscn").instantiate()
	hud.z_index = 100
	add_child(hud)
	state = MapSession.facilities.get(MapSession.current, {})
	if not state.has("stock"):
		state.stock = _generate_stock()
		state.removed = 0
	state.visited = true
	MapSession.facilities[MapSession.current] = state
	if not RunSave.write_current(): feedback = RunSave.last_error
	_render()

func _generate_stock() -> Array:
	var pools := {}
	var levels := {}
	var total := 0.0
	for role in RunProgress.members:
		levels[role] = int(RunProgress.roles.get(role, {}).get("level", 1))
		total += float(levels[role])
		pools[role] = []
	for card in CardDatabase.new().get_all():
		var number := card.id.get_slice("_",1).to_int()
		if pools.has(card.belong_to) and number >= 11 and number <= 20:
			if card.id != card.belong_to.to_lower() + "_" + str(number): continue
			if not pools[card.belong_to].any(func(other: CardData) -> bool: return other.id == card.id):
				pools[card.belong_to].append(card)
	var rates := config.weights(total / maxi(1,levels.size()))
	var stock: Array = []
	for role in levels:
		_add_stock(stock,pools[role],rates)
	while stock.size() < STOCK_SIZE:
		var roles: Array[String] = []
		var weights: Array[float] = []
		for role in levels:
			if pools[role].is_empty(): continue
			roles.append(role)
			weights.append(config.role_weight_base + float(levels[role]))
		var pick := config.weighted_index(weights)
		if pick < 0: break
		if not _add_stock(stock,pools[roles[pick]],rates): break
	var discounts := stock.filter(func(item: Dictionary) -> bool: return item.original_price < PRICES[2])
	if not discounts.is_empty():
		var item: Dictionary = discounts.pick_random()
		item.price = roundi(float(item.original_price) * 0.75)
	return stock

func _add_stock(stock: Array,pool: Array,rates: Vector3) -> bool:
	if pool.is_empty() or stock.size() >= STOCK_SIZE: return false
	var groups := [[],[],[]]
	for card: CardData in pool: groups[clampi(card.rarity-1,0,2)].append(card)
	var weights: Array[float] = []
	for i in 3: weights.append(0.0 if groups[i].is_empty() else rates[i])
	var index := config.weighted_index(weights)
	if index < 0: return false
	var card: CardData = groups[index].pick_random()
	pool.erase(card)
	stock.append({"template":card.resource_path,"original_price":PRICES[index],"price":PRICES[index],"sold":false})
	return true

func _render() -> void:
	if is_instance_valid(layout):
		remove_child(layout)
		layout.queue_free()
	layout = VBoxContainer.new()
	layout.position = Vector2(65,65)
	layout.size = Vector2(1470,770)
	layout.add_theme_constant_override("separation",24)
	add_child(layout)
	var heading := Label.new()
	heading.text = "商店"
	heading.add_theme_font_size_override("font_size",36)
	layout.add_child(heading)
	var shelf := HBoxContainer.new()
	shelf.add_theme_constant_override("separation",16)
	layout.add_child(shelf)
	for i in state.stock.size():
		var item: Dictionary = state.stock[i]
		var card := load(str(item.template)) as CardData
		if card == null: continue
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 225
		shelf.add_child(column)
		var frame := Control.new()
		frame.custom_minimum_size = Vector2(225,350)
		column.add_child(frame)
		var preview := RewardCandidate.new()
		preview.card_data = card
		preview.config = config
		preview.position = Vector2(112,175)
		preview.scale = Vector2.ONE * 0.53
		frame.add_child(preview)
		frame.tooltip_text = _details(card)
		frame.mouse_entered.connect(preview.set_hover.bind(true))
		frame.mouse_exited.connect(preview.set_hover.bind(false))
		if item.sold: preview.modulate.a = 0.45
		var buy := Button.new()
		var price := int(item.price)
		buy.text = "售罄" if item.sold else ("购买 · %d → %d 金币" % [item.original_price,price] if item.original_price != price else "购买 · %d 金币" % price)
		buy.disabled = item.sold
		buy.tooltip_text = frame.tooltip_text
		column.add_child(buy)
		buy.pressed.connect(_buy.bind(i))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",18)
	layout.add_child(actions)
	var remove := Button.new()
	var count := int(state.removed)
	remove.text = "本店删牌次数已用完" if count >= REMOVE_PRICES.size() else "删牌 · %d 金币 · 剩余 %d 次" % [REMOVE_PRICES[count],REMOVE_PRICES.size()-count]
	remove.disabled = count >= REMOVE_PRICES.size()
	actions.add_child(remove)
	remove.pressed.connect(_choose_removal)
	var leave := Button.new()
	leave.text = "返回地图"
	actions.add_child(leave)
	leave.pressed.connect(_leave)
	var notice := Label.new()
	notice.text = feedback
	layout.add_child(notice)

func _details(card: CardData) -> String:
	var result := card.effect_text()
	for keyword in card.keyword_names():
		var detail: String = KeywordGlossary.ENTRIES.get(keyword,"")
		if not detail.is_empty(): result += "\n%s：%s" % [keyword,detail]
	return result

func _buy(index: int) -> void:
	if leaving or index < 0 or index >= state.stock.size(): return
	var item: Dictionary = state.stock[index]
	if item.sold: return
	var card := load(str(item.template)) as CardData
	if card == null: return
	var price := int(item.price)
	if not MapSession.hud.spend_gold(price):
		feedback = "金币不足"
		_render()
		return
	var original := RunProgress.add_original(card)
	item.sold = true
	if RunSave.write_current():
		feedback = "已购买 " + card.card_name
	else:
		feedback = RunSave.last_error
		item.sold = false
		RunProgress.cards.erase(original)
		RunProgress.card_serial -= 1
		MapSession.hud.add_gold(price)
	_render()

func _choose_removal() -> void:
	if leaving or int(state.removed) >= REMOVE_PRICES.size(): return
	var dialog := ConfirmationDialog.new()
	dialog.title = "选择要删除的原牌"
	dialog.ok_button_text = "确认删除"
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(480,360)
	dialog.add_child(list)
	for card in RunProgress.cards:
		var id := str(card.get_meta("original_id",""))
		if id.is_empty() or card.id == "fatigue": continue
		var index := list.add_item("%s   %d点   [%s]" % [card.card_name,card.base_number,id.get_slice(":",1)])
		list.set_item_metadata(index,id)
	dialog.get_ok_button().disabled = true
	list.item_selected.connect(func(_index: int): dialog.get_ok_button().disabled = false)
	dialog.confirmed.connect(func():
		var selected := list.get_selected_items()
		if not selected.is_empty(): _remove(str(list.get_item_metadata(selected[0])))
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _remove(id: String) -> void:
	var count := int(state.removed)
	if leaving or count >= REMOVE_PRICES.size(): return
	var index := RunProgress.cards.find_custom(func(card: CardData) -> bool:
		return card.id != "fatigue" and str(card.get_meta("original_id","")) == id
	)
	if index < 0: return
	var price: int = REMOVE_PRICES[count]
	if not MapSession.hud.spend_gold(price):
		feedback = "金币不足"
		_render()
		return
	var card := RunProgress.cards[index]
	RunProgress.cards.remove_at(index)
	state.removed = count + 1
	if RunSave.write_current():
		feedback = "已删除 " + card.card_name
	else:
		feedback = RunSave.last_error
		RunProgress.cards.insert(index,card)
		state.removed = count
		MapSession.hud.add_gold(price)
	_render()

func _leave() -> void:
	if leaving: return
	leaving = true
	var wipe := await SceneWipe.cover(get_tree())
	if wipe == null:
		leaving = false
		return
	MapSession.request_commit()
	wipe.return_to_map()
