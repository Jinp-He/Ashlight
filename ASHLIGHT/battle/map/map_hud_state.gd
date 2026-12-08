class_name MapHudState
extends RefCounted
signal changed
var gold: int = 0
var brightness: int = 5
var fog_advances: int = 0
var fog_step_height: float = 110.0

func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	changed.emit()

func spend_gold(amount: int) -> bool:
	if amount < 0 or amount > gold: return false
	gold -= amount
	changed.emit()
	return true

func preview_cost(cost: int) -> Dictionary:
	var remaining: int = brightness
	var advances: int = 0
	for i in maxi(0, cost):
		remaining -= 1
		if remaining == 0:
			advances += 1
			remaining = 5
	return {"brightness":remaining,"advances":advances,"fog_distance":float(advances)*fog_step_height}

func consume_brightness(cost: int = 1) -> void:
	var result := preview_cost(cost)
	brightness = int(result.brightness)
	fog_advances += int(result.advances)
	changed.emit()

func move_one_edge() -> void:
	consume_brightness(1)
