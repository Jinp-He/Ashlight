class_name ChapterMapState
extends RefCounted
## 地图状态独立于UI和战斗，探索时间允许刷新产生小数。
var nodes: Dictionary = {}
var edges: Array = []
var current_id: String = ""
var steps: int = 0
var exploration_time: float = 0.0
var fatigue: int = 0
var battle_active: bool = false
var reward_pending: bool = false
var grace: float = 4.0
var time_per_layer: float = 2.0
var refresh_count: int = 0

func is_fogged(id: String, time: float = -1.0) -> bool:
	if not nodes.has(id): return false
	var t: float = exploration_time if time < 0.0 else time
	if t <= grace: return false
	return float(nodes[id].get("y", 0.0)) >= maxf(0.0, 1530.0 - maxf(0.0, (t - grace) / time_per_layer) * 96.0)

func neighbors(id: String) -> Array[String]:
	var result: Array[String] = []
	for edge in edges:
		if id not in edge: continue
		var other: String = str(edge[1] if str(edge[0]) == id else edge[0])
		if not nodes.has(other): continue
		if nodes[other].get("hiddenBranch", false) and not nodes[other].get("unlocked", false): continue
		result.append(other)
	return result

func return_path(target: String) -> Array[String]:
	var result: Array[String] = []
	if not nodes.has(target): return result
	if not nodes[target].get("entered", false) and target not in neighbors(current_id): return result
	var queue: Array[String] = [current_id]
	var previous: Dictionary = {current_id: ""}
	for id in queue:
		if id == target: break
		for other in neighbors(id):
			if previous.has(other): continue
			# 自动返回不能穿越尚未完成的遭遇。
			if other != target and not nodes[other].get("completed", false): continue
			previous[other] = id
			queue.append(other)
	if not previous.has(target): return result
	var cursor: String = target
	while cursor != current_id:
		result.push_front(cursor)
		cursor = str(previous[cursor])
	return result

func move_one(target: String) -> bool:
	if battle_active or reward_pending or target not in neighbors(current_id): return false
	current_id = target
	steps += 1
	exploration_time += 1.0
	if is_fogged(current_id): fatigue += 1
	nodes[target]["entered"] = true
	return true

func begin_choice() -> void:
	refresh_count = 0

func next_refresh_cost() -> float:
	if refresh_count == 0: return 0.0
	if refresh_count == 1: return 0.25
	if refresh_count == 2: return 0.5
	return 1.0 + float(refresh_count - 3) * 0.5

func can_refresh() -> bool:
	return not current_id.is_empty() and not is_fogged(current_id)

func spend_refresh() -> bool:
	if not can_refresh(): return false
	exploration_time += next_refresh_cost()
	refresh_count += 1
	# 刷新推进灰雾，但不直接增加疲劳，也不增加移动步数。
	return true
