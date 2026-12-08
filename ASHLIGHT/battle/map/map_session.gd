class_name MapSession
extends RefCounted
## 仅当前进程持有；不写磁盘存档。
static var active: bool = false
static var in_battle: bool = false
static var current: String = "0:2"
static var visited: Dictionary = {"0:2":true}
static var completed: Dictionary = {"0:2":true}
static var steps: int = 0
static var best_combo := 0
static var wins := {}
static var final_result := {}
const RESULT_SCENE := "res://battle/map/RunResult.tscn"
const BOSS_NODE := "15:2"
static var hud: MapHudState = MapHudState.new()
static var team_hp: float = -1.0
static var difficulty: int = 1
static var encounter_pool: Dictionary = {1:"Remy",2:"Grey",3:"Wangg",4:"Mafe",5:"Mafe"}

static func begin_encounter(tier: int) -> void:
	difficulty = clampi(tier,1,5)
	in_battle = true
	encounter_id=RunProgress.run_id+":"+current
	RunProgress.begin_battle()

static func finish_encounter(hp: float, skipped: bool = false) -> void:
	var category := "skipped" if skipped else ("boss" if difficulty >= 4 else ("elite" if difficulty >= 2 else "normal"))
	wins[encounter_id] = category
	team_hp = hp
	completed[current] = true
	claimed[current] = encounter_id
	in_battle = false
	request_commit()

static var map_data: Dictionary = {}
static var claimed: Dictionary = {}
static var unlocked: Dictionary = {}
static var facilities: Dictionary = {}
static var fatigue: int = 0
static var needs_commit: bool = false
static var encounter_id: String = ""
static func reset_run() -> void:
	best_combo = 0
	wins = {}
	final_result = {}
	active=true; in_battle=false; current="0:2"; visited={"0:2":true}; completed={"0:2":true}
	steps=0; hud=MapHudState.new(); team_hp=RunProgress.maximum_hp; difficulty=1
	map_data.clear(); claimed.clear(); unlocked.clear(); facilities.clear(); fatigue=0; needs_commit=false; encounter_id=""
## 后续设施结束统一调用；各设施仍可分别保存进入、结算、可用次数。
static func finish_facility(state: Dictionary = {}) -> void:
	facilities[current] = state.duplicate(true)
	if state.get("choice","") == "teaching_battle":
		wins[RunProgress.run_id+":"+current] = "skipped" if map_data.get("test_mode",false) else "teaching"
	completed[current] = true
	claimed[current] = RunProgress.run_id+":"+current
	request_commit()
static func request_commit() -> void:
	needs_commit=true


## 每次推进从起点多覆盖一条可通行道路。
static func fog_nodes() -> Dictionary:
	if hud.fog_advances <= 0: return {}
	const START := "0:2"
	var hidden: Dictionary = map_data.get("hidden", {})
	var roads := {}
	for edge in map_data.get("links", []):
		var a: String = edge[0]
		var b: String = edge[1]
		if (hidden.has(a) and not unlocked.has(a)) or (hidden.has(b) and not unlocked.has(b)):
			continue
		if not roads.has(a): roads[a] = []
		if not roads.has(b): roads[b] = []
		roads[a].append(b)
		roads[b].append(a)
	var covered := {START: 0}
	var queue: Array[String] = [START]
	for id in queue:
		var distance := int(covered[id])
		if distance >= hud.fog_advances: continue
		for other in roads.get(id, []):
			if covered.has(other): continue
			covered[other] = distance + 1
			queue.append(other)
	return covered


static func lock_result(victory: bool) -> void:
	if not final_result.is_empty(): return
	var totals := {"normal":0,"elite":0,"boss":0,"teaching":0,"fog":0,"skipped":0}
	for category in wins.values():
		if totals.has(category): totals[category] += 1
	var levels := {}
	for role in RunProgress.members:
		levels[role] = int(RunProgress.roles.get(role,{}).get("level",1))
	var relics := 0
	for facility: Dictionary in facilities.values():
		if not str(facility.get("relic","")).is_empty(): relics += 1
	final_result = {
		"victory":victory, "place":str(map_data.get("names",{}).get(current,"")).get_slice(" · ",0),
		"combo":best_combo, "explored":visited.size(), "wins":totals, "levels":levels,
		"deck":RunProgress.cards.size(), "relics":relics, "test":map_data.get("test_mode",false),
	}
	in_battle = false
	request_commit()
