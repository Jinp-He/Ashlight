class_name RewardConfig
extends Resource
@export var base_rarity := Vector3(60, 35, 5)
@export var rarity_per_level := Vector3(-3, 2, 1)
@export var rarity_level_cap := 6.0
@export var role_weight_base := 2.0
@export var route_weight_base := 2.0
@export var route_count_cap := 6
@export var epic_step := 5.0
@export var epic_guarantee_at := 20
@export var reset_on_displayed_epic := true
@export var refresh_brightness_step := 1
const GOLD_RANGES := [Vector2i(9,11), Vector2i(13,17), Vector2i(18,22), Vector2i(24,30), Vector2i(32,40)]

static func encounter_gold(map_seed: int, node_id: String, tier: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s:%d:encounter_gold" % [map_seed,node_id,tier]).hash()
	var bounds: Vector2i = GOLD_RANGES[clampi(tier,1,5)-1]
	return rng.randi_range(bounds.x,bounds.y)

@export var candidate_positions: PackedVector2Array = PackedVector2Array([Vector2(430,480),Vector2(800,480),Vector2(1170,480)])
@export var card_scale: float = 0.72
@export var aspect_scale: float = 1.0
@export var card_entry_duration: float = 0.5
@export var aspect_entry_duration: float = 0.3
@export var hover_lift: float = 24.0
@export var hover_scale: float = 1.04
@export var perspective_degrees: float = 4.0
@export var float_amplitude: Vector2 = Vector2(4,7)
@export var button_y: float = 780.0
@export var title_y: float = 125.0
@export var xp_card_scale: float = 0.36
@export var xp_hand_y: float = 800.0
@export var xp_center_spacing: float = 80.0
@export var xp_fan_degrees: float = 3.0
@export var xp_hover_scale: float = 1.4
@export var xp_hover_bottom_margin: float = 1.0
@export var choice_outline_pixels: float = 5.0
@export var choice_hover_dim_alpha: float = 0.5
@export var choice_dim_fade_out: float = 0.1
@export var choice_dim_fade_in: float = 0.4
@export var shade_fade_duration: float = 0.2
@export var shade_fade_in_duration: float = 0.2
@export var xp_expand_duration: float = 0.1
@export var xp_restore_duration: float = 0.2
@export var normal_xp: int = 1
@export var elite_xp: int = 2
@export var boss_xp: int = 3

func weights(average: float, misses: int = 0) -> Vector3:
	var base := base_rarity + rarity_per_level * clampf(average - 1.0, 0.0, rarity_level_cap - 1.0)
	var epic := 100.0 if misses >= epic_guarantee_at - 1 else minf(100.0, base.z + epic_step * misses)
	var ratio := (100.0 - epic) / maxf(0.001, base.x + base.y)
	return Vector3(base.x * ratio, base.y * ratio, epic)

func weighted_index(weights_list: Array[float]) -> int:
	var total := 0.0
	for weight in weights_list:
		total += maxf(0.0, weight)
	if total <= 0.0: return -1
	var roll := randf() * total
	var last := -1
	for i in weights_list.size():
		if weights_list[i] <= 0.0: continue
		last = i
		roll -= weights_list[i]
		if roll < 0.0: return i
	return last

func sample_slot(pool: Array[CardData], snapshot: Dictionary, slot: String, w: Vector3) -> CardData:
	var roles: Array[String] = []
	var role_weights: Array[float] = []
	for role: String in snapshot.levels:
		if not pool.any(func(card: CardData) -> bool:
			return card.belong_to == role and w[clampi(card.rarity - 1, 0, 2)] > 0.0
		): continue
		roles.append(role)
		role_weights.append(1.0 if slot == "free" else role_weight_base + float(snapshot.levels[role]))
	var index := weighted_index(role_weights)
	if index < 0: return null
	var role := roles[index]
	var eligible := pool.filter(func(card: CardData) -> bool: return card.belong_to == role)
	if slot == "fit":
		var counts: Dictionary = snapshot.routes[role]
		var route_weights: Array[float] = [
			route_weight_base + mini(int(counts.A), route_count_cap),
			route_weight_base + mini(int(counts.B), route_count_cap),
		]
		var route := "A" if weighted_index(route_weights) == 0 else "B"
		var filtered := eligible.filter(func(card: CardData) -> bool: return card.matches_route(role, route))
		if filtered.any(func(card: CardData) -> bool: return w[clampi(card.rarity - 1, 0, 2)] > 0.0):
			eligible = filtered
	var groups: Array = [[], [], []]
	for card in eligible:
		groups[clampi(card.rarity - 1, 0, 2)].append(card)
	var available: Array[float] = []
	for i in 3:
		available.append(0.0 if groups[i].is_empty() else w[i])
	var rarity := weighted_index(available)
	if rarity < 0: return null
	return groups[rarity].pick_random()

func sample_victory(snapshot: Dictionary) -> Dictionary:
	var pool: Array[CardData] = []
	for card in CardDatabase.new().get_all():
		var suffix := card.id.get_slice("_", 1).to_int()
		if snapshot.levels.has(card.belong_to) and suffix >= 11 and suffix <= 20:
			pool.append(card)
	var picks := {}
	var base := weights(snapshot.average)
	var chance := weights(snapshot.average, snapshot.misses)
	for slot in ["chance", "fit", "free"]:
		var w := chance if slot == "chance" else base
		var card := sample_slot(pool, snapshot, slot, w)
		if card == null and slot == "chance":
			card = sample_slot(pool, snapshot, slot, base)
		if card == null: continue
		picks[slot] = card
		pool = pool.filter(func(other: CardData) -> bool:
			return other.id != card.id
		)
	var cards: Array[CardData] = []
	for slot in ["fit", "free", "chance"]:
		if picks.has(slot): cards.append(picks[slot])
	return {"cards": cards, "chance_epic": picks.has("chance") and picks.chance.rarity == 3}
