class_name RunProgress
extends RefCounted
## 当前整局的权威状态；RunSave只在安全地图检查点序列化。战斗过程不写盘。
static var roles: Dictionary = {}
static var cards: Array[CardData] = []
static var aspects: Array[String] = []
static var epic_misses: int = 0
static var refreshes: int = 3
static var battle: Dictionary = {}
static var _serial: int = 0
static var _cleanup_connected: bool = false
static func ensure() -> void:
	if not _cleanup_connected and Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.tree_exiting.connect(_release_resources,CONNECT_ONE_SHOT)
		_cleanup_connected=true
	for uid in ["Zhouzhou", "Irene", "Rocket"]:
		if not roles.has(uid): roles[uid] = {"level": 1, "xp": 0.0, "mastery":1}
	if battle.is_empty(): begin_battle()
static func begin_battle() -> void:
	_serial += 1
	battle = {"id": _serial, "claimed": false, "remaining": 0, "used_roles": [], "queue": [], "phase": "combat", "role": "", "candidates": []}
static func reset_run() -> void:
	epic_misses = 0
	roles.clear(); cards.clear(); aspects.clear(); refreshes = 3; battle.clear(); _serial=0; card_serial=0; run_id=str(Time.get_unix_time_from_system())+"-"+str(randi()); members.assign(["Zhouzhou","Irene","Rocket"]); maximum_hp=99.0; ensure()
static func refresh_count() -> int: return refreshes
static func add_refreshes(amount: int) -> void: refreshes = maxi(0, refreshes + amount)
static func spend_refresh() -> bool:
	if refreshes <= 0: return false
	refreshes -= 1
	return true
static func reset_refreshes(amount: int = 3) -> void: refreshes = maxi(0, amount)
static func has_aspect(id: String) -> bool: return aspects.has(id)
static func grant_aspect(id: String) -> bool:
	if aspects.has(id): return false
	aspects.append(id)
	return true
static func sync_role(unit: UnitRoot) -> void:
	var info := unit.get_xp_info()
	roles[unit.unit_id] = {"level": int(info.level), "xp": float(info.current), "mastery":unit.mastery}
static var run_id: String = ""
static var members: Array[String] = ["Zhouzhou","Irene","Rocket"]
static var maximum_hp: float = 99.0
static var card_serial: int = 0
static func save_deck(_hand) -> void:
	pass # 正式牌库只通过显式增删改接口更新，绝不拼接战斗牌堆。
static func add_original(template: CardData) -> CardData:
	var original := template.duplicate(true) as CardData
	card_serial += 1
	original.set_meta("original_id",run_id+":"+str(card_serial))
	original.set_meta("template_path",template.resource_path if not template.resource_path.is_empty() else str(template.get_meta("template_path","")))
	cards.append(original)
	return original
static func remove_original(original_id: String) -> bool:
	for card in cards:
		if str(card.get_meta("original_id",""))==original_id:
			cards.erase(card)
			return true
	return false
static func initialize_originals() -> void:
	if not cards.is_empty() or card_serial > 0: return
	for member in members:
		var config := load("res://data/starting_decks/"+member.to_snake_case()+".tres") as StartingDeckData
		for template in config.cards: add_original(template)

static func _release_resources() -> void:
	cards.clear()

static func update_original(original_id: String, changes: Dictionary) -> bool:
	for card in cards:
		if str(card.get_meta("original_id","")) != original_id: continue
		if changes.has("color"):
			if int(changes.color)<0 or int(changes.color)>3:return false
		if changes.has("number"):
			if int(changes.number)<1 or int(changes.number)>5:return false
		if changes.has("color"):card.uno_color=int(changes.color)
		if changes.has("number"):card.base_number=int(changes.number)
		if changes.has("enhanced"):card.enhanced=bool(changes.enhanced)
		return true
	return false


## 只统计正式原牌，重复原牌按实际张数计入。
static func route_counts(role: String) -> Dictionary:
	var result: Dictionary = {"A": 0, "B": 0}
	for card in cards:
		if card == null: continue
		if card.matches_route(role, "A"): result["A"] += 1
		if card.matches_route(role, "B"): result["B"] += 1
	return result

static func originals_by_route(role: String, route: String) -> Array[CardData]:
	var result: Array[CardData] = []
	for card in cards:
		if card != null and card.matches_route(role, route): result.append(card)
	return result


const ROLE_ALIGNMENT := {
	"Zhouzhou": {"order":"混乱", "morality":"善良"},
	"Irene": {"order":"守序", "morality":"邪恶"},
	"Rocket": {"order":"守序", "morality":"善良"},
}

static func majority_alignment(axis: String) -> String:
	if axis not in ["order", "morality"]: return ""
	var counts := {}
	for member in members:
		var profile: Dictionary = ROLE_ALIGNMENT.get(member, {})
		var tendency := str(profile.get(axis, ""))
		if tendency.is_empty(): continue
		counts[tendency] = int(counts.get(tendency, 0)) + 1
		if counts[tendency] >= 2: return tendency
	return ""
