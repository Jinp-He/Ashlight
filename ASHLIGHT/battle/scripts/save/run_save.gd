class_name RunSave
extends RefCounted
const VERSION: int = 1
const MAP_VERSION: String = "ashlight-layout-preview-1"
static var path: String = "user://run_save.json"
static var last_error: String = ""

static func snapshot() -> Dictionary:
	var originals: Array = []
	for card in RunProgress.cards:
		originals.append({"instance_id":str(card.get_meta("original_id","")),"template":str(card.get_meta("template_path",card.resource_path)),"id":card.id,"color":card.uno_color,"number":card.base_number,"enhanced":card.enhanced,"upgrade_level":card.upgrade_level})
	return {"version":VERSION,"map_version":MAP_VERSION,"run_id":RunProgress.run_id,"members":RunProgress.members,"max_hp":RunProgress.maximum_hp,"hp":MapSession.team_hp,"roles":RunProgress.roles,"aspects":RunProgress.aspects,"epic_misses":RunProgress.epic_misses,"refreshes":RunProgress.refreshes,"card_serial":RunProgress.card_serial,"cards":originals,"map":MapSession.map_data,"current":MapSession.current,"visited":MapSession.visited,"completed":MapSession.completed,"claimed":MapSession.claimed,"unlocked":MapSession.unlocked,"facilities":MapSession.facilities,"steps":MapSession.steps,"fatigue":MapSession.fatigue,"gold":MapSession.hud.gold,"brightness":MapSession.hud.brightness,"fog_advances":MapSession.hud.fog_advances,"fog_step_height":MapSession.hud.fog_step_height,"encounter_id":MapSession.encounter_id,"best_combo":MapSession.best_combo,"wins":MapSession.wins,"final_result":MapSession.final_result}

static func validate(data: Variant) -> String:
	if not data is Dictionary: return "存档损坏：根数据无效。"
	if data.get("version")!=VERSION or data.get("map_version")!=MAP_VERSION: return "存档版本不兼容。"
	for key in ["run_id","members","roles","cards","map","current","visited","completed","claimed","unlocked","facilities","steps","fatigue","gold","brightness","fog_advances","fog_step_height","max_hp","hp","aspects","refreshes","card_serial"]:
		if not data.has(key): return "存档缺少字段："+key
	if not data.map is Dictionary or not data.map.get("points") is Dictionary or not data.map.get("links") is Array or not data.map.get("names") is Dictionary:return "地图数据损坏。"
	for key in ["steps","fatigue","gold","brightness","fog_advances","fog_step_height","max_hp","hp","refreshes","card_serial"]:
		if not (data[key] is int or data[key] is float):return "存档数值类型损坏："+key
	for key in ["visited","completed","claimed","unlocked","facilities"]:
		if not data[key] is Dictionary:return "存档状态损坏："+key
	if not data.current is String or not data.run_id is String:return "存档标识损坏。"
	for id in data.map.points:
		var xy: Variant = data.map.points[id]
		if not xy is Array or xy.size()!=2 or not data.map.names.has(id):return "节点坐标或名称损坏。"
	for edge in data.map.links:
		if not edge is Array or edge.size()!=2 or not data.map.points.has(edge[0]) or not data.map.points.has(edge[1]):return "道路引用损坏。"
	if not data.map.points.has(data.current):return "地图位置无效。"
	if data.brightness<1 or data.brightness>5 or data.gold<0 or data.fatigue<0 or data.max_hp<=0 or data.hp<0 or data.hp>data.max_hp:return "存档资源数值无效。"
	if not data.cards is Array or not data.roles is Dictionary or not data.members is Array or not data.aspects is Array:return "队伍数据损坏。"
	for member in data.members:
		if not data.roles.has(member) or not data.roles[member] is Dictionary or not data.roles[member].has_all(["level","xp"]):return "缺少角色成长数据。"
	var ids: Dictionary = {}
	for item in data.cards:
		if not item is Dictionary or not item.get("template","").begins_with("res://data/cards/") or not ResourceLoader.exists(item.template):return "卡牌模板缺失。"
		if str(item.get("instance_id","")).is_empty() or ids.has(item.instance_id):return "原牌标识缺失或重复。"
		if not item.has_all(["color","number","enhanced","id"]):return "卡牌记录不完整。"
		if item.color<0 or item.color>3 or item.number<1 or item.number>5:return "卡牌永久数值无效。"
		var upgrade: Variant = item.get("upgrade_level", 0)
		if not (upgrade is int or upgrade is float) or upgrade < 0 or upgrade != floorf(float(upgrade)): return "卡牌强化等级无效。"
		ids[item.instance_id]=true
	for field in ["wins","final_result"]:
		if data.has(field) and not data[field] is Dictionary: return "本局统计数据无效。"
	return ""

static func read_data() -> Dictionary:
	last_error=""
	if not FileAccess.file_exists(path):last_error="暂无可继续的游戏";return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:last_error="无法读取存档。";return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:last_error="存档损坏："+parser.get_error_message();return {}
	var envelope: Variant = parser.data
	if not envelope is Dictionary or not envelope.get("payload") is String:last_error="存档损坏。";return {}
	if envelope.get("checksum")!=str(envelope.payload).sha256_text():last_error="存档校验失败。";return {}
	if parser.parse(envelope.payload) != OK:last_error="存档内容损坏。";return {}
	var data: Variant = parser.data
	last_error=validate(data)
	return data if last_error.is_empty() else {}

static func write_current() -> bool:
	var data:=snapshot()
	last_error=validate(data)
	if not last_error.is_empty():return false
	var payload:=JSON.stringify(data)
	var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null:last_error="无法创建存档临时文件。";return false
	file.store_string(JSON.stringify({"payload":payload,"checksum":payload.sha256_text()}));file.flush()
	var write_error: int = file.get_error()
	file.close()
	if write_error!=OK:last_error="写入存档失败。";return false
	var absolute:=ProjectSettings.globalize_path(path)
	var backup:=absolute+".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup):DirAccess.remove_absolute(backup)
		if DirAccess.rename_absolute(absolute,backup)!=OK:last_error="无法保留旧存档。";return false
	if DirAccess.rename_absolute(absolute+".tmp",absolute)!=OK:
		if FileAccess.file_exists(backup):DirAccess.rename_absolute(backup,absolute)
		last_error="无法替换正式存档，已保留旧进度。";return false
	MapSession.needs_commit=false
	return true

static func restore(data: Dictionary) -> bool:
	last_error=validate(data)
	if not last_error.is_empty():return false
	var restored: Array[CardData] = []
	for item in data.cards:
		var card := (load(item.template) as CardData).duplicate(true) as CardData
		card.uno_color=int(item.color);card.base_number=int(item.number);card.number_spread=0;card.enhanced=bool(item.enhanced)
		card.upgrade_level = int(item.get("upgrade_level", 0))
		card.set_meta("original_id",item.instance_id);card.set_meta("template_path",item.template);restored.append(card)
	RunProgress.reset_run();MapSession.reset_run()
	RunProgress.epic_misses = maxi(0, int(data.get("epic_misses", 0)))
	RunProgress.run_id=data.run_id;RunProgress.members.assign(data.members);RunProgress.maximum_hp=float(data.max_hp)
	RunProgress.roles=data.roles.duplicate(true);RunProgress.aspects.assign(data.aspects);RunProgress.refreshes=int(data.refreshes);RunProgress.card_serial=int(data.card_serial);RunProgress.cards=restored
	MapSession.map_data=data.map.duplicate(true);MapSession.current=data.current
	MapSession.best_combo = int(data.get("best_combo",0))
	MapSession.wins = data.get("wins",{}).duplicate(true)
	MapSession.final_result = data.get("final_result",{}).duplicate(true)
	MapSession.visited=data.visited.duplicate();MapSession.completed=data.completed.duplicate();MapSession.claimed=data.claimed.duplicate();MapSession.unlocked=data.unlocked.duplicate();MapSession.facilities=data.facilities.duplicate(true)
	MapSession.steps=int(data.steps);MapSession.fatigue=int(data.fatigue);MapSession.team_hp=float(data.hp)
	MapSession.hud.gold=int(data.gold);MapSession.hud.brightness=int(data.brightness);MapSession.hud.fog_advances=int(data.fog_advances);MapSession.hud.fog_step_height=float(data.fog_step_height)
	MapSession.encounter_id=str(data.get("encounter_id",""))
	return true

