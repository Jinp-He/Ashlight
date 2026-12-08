class_name BattlePreparation
extends RefCounted
## 仅预热资源，不创建战斗节点，不写玩家状态。
static var cached: Dictionary = {}
static var requested: Dictionary = {}
static var switching: bool = false
const SCENE: String = "res://battle/Battle.tscn"

static func request(path: String) -> void:
	if cached.has(path) or requested.has(path) or not ResourceLoader.exists(path): return
	var error: int = ResourceLoader.load_threaded_request(path)
	if error == OK: requested[path] = true

static func warm() -> void:
	request(SCENE)
	for role in ["zhouzhou","irene","rocket"]: request("res://data/starting_decks/"+role+".tres")
	for faction in ["player","enemy"]:
		for role in (["Zhouzhou","Irene","Rocket"] if faction=="player" else ["Remy","Grey","Wangg","Mafe"]):
			var folder: String = "res://assets/units/"+faction+"/"+role
			for file in DirAccess.get_files_at(folder):
				if file.ends_with(".png"): request(folder+"/"+file)
	# 卡图是路径字符串，不会随卡牌Resource自动读取。
	for card in RunProgress.cards:
		if card != null and not card.art_path.is_empty(): request(card.art_path)

static func collect_ready() -> void:
	for path in requested.keys():
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource: Resource = ResourceLoader.load_threaded_get(path)
			cached[path] = resource
			requested.erase(path)
			if resource is StartingDeckData:
				for card in resource.cards:
					if card != null and not card.art_path.is_empty(): request(card.art_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			requested.erase(path)

static func enter(host: Node) -> bool:
	if switching: return false
	switching = true
	var started: int = Time.get_ticks_msec()
	warm()
	while requested.has(SCENE) and is_instance_valid(host) and host.is_inside_tree():
		collect_ready()
		await host.get_tree().process_frame
	if not is_instance_valid(host) or not host.is_inside_tree():
		switching = false
		return false
	var scene := cached.get(SCENE) as PackedScene
	if scene == null:
		switching = false
		push_error("战斗场景准备失败")
		return false
	var wipe := await SceneWipe.cover(host.get_tree())
	if wipe == null:
		switching = false
		return false
	var loaded: int = Time.get_ticks_msec()
	var battle := scene.instantiate()
	var units := battle.get_node("Units")
	# 在入树前移除默认敌人，避免其_ready创建血条、动画及立绘后再销毁。
	for unit in units.get_children():
		if unit is UnitRoot and unit.unit_faction == "enemy":
			units.remove_child(unit)
			unit.free()
	var enemy := UnitRoot.new()
	enemy.unit_id = str(MapSession.map_data.get("encounters", {}).get(MapSession.current, {}).get("monster", MapSession.encounter_pool[MapSession.difficulty]))
	enemy.unit_faction = "enemy"
	enemy.position = Vector2(1120,510)
	units.add_child(enemy)
	battle.set_meta("encounter_prepared",true)
	var instantiated: int = Time.get_ticks_msec()
	assert(wipe.phase == "black")
	wipe.reveal_after_change()
	var error: int = host.get_tree().change_scene_to_node(battle)
	if error != OK:
		battle.free()
		wipe.reveal()
	switching = false
	print("[BattlePreparation] wait_ms=%d instantiate_ms=%d submit_ms=%d" % [loaded-started, instantiated-loaded, Time.get_ticks_msec()-instantiated])
	return error == OK

