extends Node
func _ready() -> void:
	var state := ChapterMapState.new()
	state.nodes = {"a": {"y":1530,"entered":true,"completed":true}, "b":{"y":1434}, "c":{"y":1338}}
	state.edges = [["a","b"],["b","c"]]
	state.current_id = "a"
	state.begin_choice()
	var failures := 0
	for expected in [0.0,0.25,0.5,1.0,1.5,2.0]:
		if state.next_refresh_cost() != expected or not state.spend_refresh(): failures += 1
		# 用安全的顶部位置测完整收费序列。
		state.nodes.a.y = 0
	if state.steps != 0 or state.fatigue != 0: failures += 1
	state.exploration_time = 20
	state.nodes.a.y = 1530
	if state.can_refresh() or state.spend_refresh(): failures += 1
	if not state.move_one("b") or state.fatigue != 1: failures += 1
	state.battle_active = true
	if state.move_one("c"): failures += 1
	print("MAP_STATE failures=", failures)
	get_tree().quit(1 if failures else 0)
