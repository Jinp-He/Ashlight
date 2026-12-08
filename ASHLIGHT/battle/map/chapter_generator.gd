extends RefCounted
const VERSION := "G24"
const VILLAGE_EVENT_PERCENT := 80
const START := "0:2"
const PUBLIC_ROOMS := 44
const TURN_MIN := 4
const TURN_MAX := 8
const RUN_MAX := 3
const GRID := 8
const DIRS := [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]
const BOSS := "15:2"
const PLACES := ["强盗","哇哇村","荒野（母神信徒）","石心城","缄默院","塞壬镇"]
const CHAPTER_TWO := ["古国遗迹","历史碑文","兽群","真理之墙","烛村","法师塔","龙骨之地","灰雾深处"]
const BATTLE_BUDGET := 25
const MIN_BATTLES := 8
const MAX_BATTLES := 10
const MIN_STEPS := 12
const SPACING := 110.0

static func share(seed_value: int, version: String = VERSION) -> String:
	return "ASH-1-%s-%d" % [version, seed_value]

static func generate(code: String) -> Dictionary:
	var parts := code.strip_edges().to_upper().split("-")
	if parts.size() != 4 or parts[0] != "ASH" or not parts[3].is_valid_int():
		return {"error":"分享码格式应为 ASH-1-%s-数字" % VERSION}
	if parts[1] != "1" or parts[2] not in [VERSION, "G23", "G22"]:
		return {"error":"当前版本无法复现该章节或生成版本。"}
	var seed_value := parts[3].to_int()
	if seed_value < 0 or seed_value > 2147483647:
		return {"error":"根种子必须在 0～2147483647 之间。"}
	for attempt in 300:
		var result := _attempt(seed_value, attempt, parts[2])
		if not result.is_empty(): return result
	return {"error":"300 次生成尝试均未满足地图约束：" + code}

static func distances(graph: Dictionary, start: String, blocked: String = "") -> Dictionary:
	var result := {start: 0}
	var queue: Array = [start]
	for id in queue:
		for other in graph[id]:
			if other == blocked or result.has(other): continue
			result[other] = int(result[id]) + 1
			queue.append(other)
	return result

static func _connect(graph: Dictionary, edges: Array, a: String, b: String) -> void:
	graph[a].append(b)
	graph[b].append(a)
	edges.append([a,b])

static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0,i)
		var item: Variant = items[i]
		items[i] = items[j]
		items[j] = item

static func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID and cell.y < GRID

static func _id(cell: Vector2i) -> String:
	if cell == Vector2i(0,7): return START
	if cell == Vector2i(7,0): return BOSS
	return "g%d:%d" % [cell.x,cell.y]

static func _add_cell(cells: Dictionary, graph: Dictionary, cell: Vector2i) -> String:
	var id := _id(cell)
	cells[cell] = id
	graph[id] = []
	return id

static func _fight_range(graph: Dictionary, battles: Dictionary) -> Vector2i:
	var distance := distances(graph, START)
	var low := {START:0}
	var high := {START:0}
	var order := distance.keys()
	order.sort_custom(func(a: String,b: String) -> bool: return distance[a] < distance[b])
	for id in order:
		for other in graph[id]:
			if int(distance[other]) != int(distance[id]) + 1: continue
			var cost := int(battles.has(other))
			low[other] = mini(int(low.get(other,999)),int(low[id])+cost)
			high[other] = maxi(int(high.get(other,0)),int(high[id])+cost)
	return Vector2i(low[BOSS],high[BOSS])

static func _attempt(seed_value: int, attempt: int, version: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 1009 + attempt
	var cells := {}
	var graph := {}
	var edges: Array = []
	var cell := Vector2i(0,7)
	var main: Array = [_add_cell(cells,graph,cell)]
	var remaining := Vector2i(7,7)
	var direction := rng.randi_range(0,1)
	var turns := -1
	while remaining.x + remaining.y > 0:
		if remaining[direction] == 0: return {}
		var count := rng.randi_range(1, mini(RUN_MAX,remaining[direction]))
		remaining[direction] -= count
		for i in count:
			cell += DIRS[direction]
			var id := _add_cell(cells,graph,cell)
			_connect(graph,edges,main.back(),id)
			main.append(id)
		turns += 1
		direction = 1-direction
	if turns < TURN_MIN or turns > TURN_MAX: return {}
	var camp: String = main[main.size()-2]
	while cells.size() < PUBLIC_ROOMS:
		var frontier: Array = []
		for host: Vector2i in cells:
			if cells[host] == BOSS: continue
			for step: Vector2i in DIRS:
				var next := host + step
				if _inside(next) and not cells.has(next): frontier.append([host,next])
		if frontier.is_empty(): return {}
		var pair: Array = frontier[rng.randi_range(0,frontier.size()-1)]
		_connect(graph,edges,cells[pair[0]],_add_cell(cells,graph,pair[1]))
	var loops: Array = []
	for host: Vector2i in cells:
		for step: Vector2i in [Vector2i.RIGHT,Vector2i.UP]:
			var next := host + step
			if not cells.has(next) or BOSS in [cells[host],cells[next]]: continue
			if cells[next] not in graph[cells[host]]: loops.append([cells[host],cells[next]])
	_shuffle(loops,rng)
	for i in mini(loops.size(),rng.randi_range(3,6)):
		_connect(graph,edges,loops[i][0],loops[i][1])
	var public_graph := graph.duplicate(true)
	var public_dist := distances(public_graph,START)
	var holes: Array = []
	for y in GRID:
		for x in GRID:
			var hole := Vector2i(x,y)
			if not cells.has(hole): holes.append(hole)
	_shuffle(holes,rng)
	var hidden := {}
	var secret_edges: Array = []
	var passage := ""
	var reward := ""
	for hole: Vector2i in holes:
		for step: Vector2i in [Vector2i.RIGHT,Vector2i.UP]:
			if not cells.has(hole-step) or not cells.has(hole+step): continue
			var a: String = cells[hole-step]
			var b: String = cells[hole+step]
			if BOSS in [a,b] or int(distances(graph,a)[b]) <= 2: continue
			passage = _add_cell(cells,graph,hole)
			hidden[passage] = a
			_connect(graph,edges,a,passage)
			_connect(graph,edges,passage,b)
			secret_edges.append_array([[a,passage],[passage,b]])
			break
		if not passage.is_empty(): break
	if passage.is_empty(): return {}
	for hole: Vector2i in holes:
		if cells.has(hole): continue
		for step: Vector2i in DIRS:
			var host := hole + step
			if not cells.has(host) or cells[host] in [BOSS,passage]: continue
			reward = _add_cell(cells,graph,hole)
			hidden[reward] = cells[host]
			_connect(graph,edges,cells[host],reward)
			break
		if not reward.is_empty(): break
	if reward.is_empty(): return {}
	var full_dist := distances(graph,START)
	if distances(graph,START,camp).has(BOSS) or int(full_dist[BOSS]) < MIN_STEPS: return {}
	var kinds := {START:"起点",BOSS:"最终Boss",camp:"篝火",passage:"隐藏通路",reward:"宝箱"}
	var order := public_graph.keys()
	_shuffle(order,rng)
	var shops: Array = []
	for id in order:
		if not kinds.has(id) and int(public_dist[id]) == 4:
			shops.append(id)
			kinds[id] = "商店"
			break
	if shops.is_empty(): return {}
	var shop_dist := distances(graph,shops[0])
	var second_order := order.duplicate()
	second_order.sort_custom(func(a: String,b: String) -> bool:
		return absi(int(public_dist[a])-10) < absi(int(public_dist[b])-10)
	)
	for id in second_order:
		if kinds.has(id) or int(shop_dist[id]) < 5 or int(public_dist[id]) <= 4: continue
		shops.append(id)
		kinds[id] = "商店"
		break
	if shops.size() != 2: return {}
	var camps: Array = [camp]
	for id in order:
		if kinds.has(id) or int(full_dist[id]) < 5: continue
		var d := distances(graph,id)
		if camps.any(func(other: String) -> bool: return int(d[other]) < 5): continue
		camps.append(id)
		kinds[id] = "篝火"
		if camps.size() == 3: break
	if camps.size() != 3: return {}
	# 按连通战斗节点组限制节奏，边界和隐藏边均计入。
	var workshops: Array = []
	if version != "G22":
		for id in order:
			if kinds.has(id) or int(public_dist[id]) < 4: continue
			if not workshops.is_empty() and int(distances(graph,workshops[0])[id]) < 5: continue
			kinds[id] = "工坊"
			workshops.append(id)
			if workshops.size() == 2: break
		if workshops.size() != 2: return {}
	var battles := {BOSS:true}
	var village := ""
	var village_event := false
	if version == VERSION:
		var village_rng := RandomNumberGenerator.new()
		village_rng.seed = seed_value + 184791
		village_event = village_rng.randi_range(1,100) <= VILLAGE_EVENT_PERCENT
		for id in order:
			if kinds.has(id) or int(public_dist[id]) < 3: continue
			village = id
			break
		if village.is_empty(): return {}
		kinds[village] = "事件" if village_event else "危险的仿制品"
		if not village_event: battles[village] = true
	for id in order:
		if battles.size() == BATTLE_BUDGET: break
		if kinds.has(id): continue
		battles[id] = true
		if _combat_group(graph,battles,id) > 3: battles.erase(id)
	if battles.size() != BATTLE_BUDGET: return {}
	var open_range := _fight_range(graph,battles)
	var public_range := _fight_range(public_graph,battles)
	for result: Vector2i in [public_range,open_range]:
		if result.x < MIN_BATTLES or result.y > MAX_BATTLES: return {}
	# 多源扩展，每个公开地点沿普通道路连成一片。
	var regions := {START:"坎特伯雷",BOSS:"古国遗迹",camp:"古国遗迹"}
	var queue: Array = [START,BOSS,camp]
	var places := PLACES.duplicate()
	if not village.is_empty():
		regions[village] = "哇哇村"
		queue.append(village)
		places.erase("哇哇村")
	_shuffle(places,rng)
	for id in order:
		if places.is_empty(): break
		if regions.has(id): continue
		regions[id] = places.pop_back()
		queue.append(id)
	for id in queue:
		for other in public_graph[id]:
			if regions.has(other): continue
			regions[other] = regions[id]
			queue.append(other)
	var encounters := {}
	var names := {}
	var points := {}
	var grid_cells := {}
	for pos: Vector2i in cells:
		var id: String = cells[pos]
		points[id] = [60.0 + pos.x * 100.0, 45.0 + pos.y * SPACING]
		grid_cells[id] = [pos.x,pos.y]
		var region: String = regions.get(id,regions.get(hidden.get(id,""),"公共道路"))
		if battles.has(id):
			var tier := 5 if id == BOSS else 1 if id == village else (rng.randi_range(1,3) if int(public_dist[id]) >= 5 else 1)
			var monster: String = ["","Remy","Grey","Wangg","Mafe","Mafe"][tier]
			var low: int = [0,6,20,35,60,100][tier]
			var high: int = [0,12,30,49,79,139][tier]
			# 保持旧分享码下后续房间的随机序列，金币用独立的遭遇随机数。
			rng.randi_range(low,high)
			encounters[id] = {"tier":tier,"monster":monster,"gold":RewardConfig.encounter_gold(seed_value,id,tier)}
			if id != village: kinds[id] = ["","普通战","小精英","大精英","隐藏Boss","最终Boss"][tier]
		names[id] = region + " · " + str(kinds.get(id,"事件"))
	return {"seed":seed_value,"version":version,"share":share(seed_value,version),"attempt":attempt+1,
		"config":{"layer_spacing":SPACING,"fog_base_y":45.0 + 7 * SPACING},
		"points":points,"grid_cells":grid_cells,"links":edges,"names":names,"main":main,"turns":turns,
		"shortcuts":secret_edges,"hidden":hidden,"encounters":encounters,"shops":shops,"camps":camps,"workshops":workshops,
		"shortest_steps":full_dist[BOSS],"shortest_fights":[open_range.x,open_range.y],
		"public_fights":[public_range.x,public_range.y],
		"village":village,"village_event":village_event}

static func _combat_group(graph: Dictionary, battles: Dictionary, start: String) -> int:
	var queue: Array = [start]
	var seen := {start:true}
	for id in queue:
		for other in graph[id]:
			if not battles.has(other) or seen.has(other): continue
			seen[other] = true
			queue.append(other)
	return queue.size()
