extends Node
var failures := 0
func _ready() -> void:
	call_deferred("run")
	get_tree().create_timer(55).timeout.connect(func() -> void: get_tree().quit(2))
func check(ok:bool,msg:String) -> void:
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func run() -> void:
	RunProgress.reset_run()
	var b:=load("res://battle/Battle.tscn").instantiate() as BattleRoot
	add_child(b);b.skip_battle_animations=true
	await get_tree().create_timer(2).timeout
	var hand:=get_tree().get_first_node_in_group("hand_manager") as HandManager
	var cfg:=b.reward_config
	for level in range(1,7):
		var sampled:=cfg.sample_cards("Zhouzhou",level)
		var names:=[]
		for cd in sampled:names.append(cd.card_name)
		check(sampled.size()==3 and names.size()==3 and names[0]!=names[1] and names[1]!=names[2] and names[0]!=names[2],"rarity sample unique at level %d" % level)
	var first:=b._find_unit("Remy");first.damage(99999);first.die()
	await get_tree().create_timer(0.7).timeout
	for unit in b._get_units():
		if unit.unit_faction=="enemy" and unit.get_current_hp()>0:unit.damage(99999);unit.die()
	await get_tree().create_timer(2).timeout
	var rewards:=b._victory_rewards
	check(is_instance_valid(rewards) and rewards.phase=="xp" and RunProgress.battle.remaining==5,"victory claims five XP once including elite reserve")
	check(hand._cards.is_empty() and rewards.xp_cards.size()==5 and hand._hand_locked,"battle hand collected and input remains locked")
	b._start_victory_rewards()
	check(RunProgress.battle.remaining==5,"duplicate victory call awards nothing")
	check(not await rewards.assign_experience("Remy") and RunProgress.battle.remaining==5,"invalid XP target consumes nothing")
	await rewards.assign_experience("Zhouzhou")
	check(rewards.phase=="cards" and RunProgress.battle.remaining==4 and RunProgress.roles.Zhouzhou.xp==1,"first XP opens role card choice")
	check(rewards.candidates.all(func(c):return c.card_data.belong_to=="Zhouzhou"),"role-specific card pool")
	await rewards.refresh()
	check(RunProgress.refresh_count()==2 and rewards.selected_index==-1,"refresh spends shared count and clears selection")
	await rewards.skip()
	check(rewards.phase=="xp" and RunProgress.battle.used_roles.has("Zhouzhou"),"skip consumes role chance and returns to XP")
	await rewards.assign_experience("Zhouzhou")
	check(RunProgress.roles.Zhouzhou.level==2 and rewards.phase=="aspects","second XP upgrades then offers Zhouzhou aspect without another card choice")
	await rewards.refresh()
	check(RunProgress.refresh_count()==1,"aspect refresh shares card budget")
	rewards.selected_index=0
	var aspect_id:=rewards.candidates[0].aspect_id
	rewards.candidates[0].select(true)
	await rewards.confirm()
	check(RunProgress.has_aspect(aspect_id) and rewards.phase=="xp","aspect confirmation applies once then resumes XP")
	await rewards.assign_experience("Irene")
	rewards.selected_index=0
	var card:=rewards.candidates[0].card_data
	rewards.candidates[0].select(true)
	var before:=RunProgress.cards.size()
	await rewards.confirm()
	check(RunProgress.cards.size()==before+1 and hand.deck.draw_pile.has(card),"confirmed card enters shared run deck once")
	await rewards.assign_experience("Irene")
	check(RunProgress.roles.Irene.level==2 and rewards.phase=="aspects" and rewards.candidates.all(func(c):return AspectCatalog.ITEMS[c.aspect_id].role=="Irene"),"Irene upgrades and opens own aspect pool")
	await rewards.skip()
	await rewards.assign_experience("Rocket")
	await rewards.skip()
	check(rewards.phase=="done" and RunProgress.battle.remaining==0 and not rewards.shade.visible and hand._hand_locked,"all XP and choices finish without restarting combat")
	var saved_level:int=RunProgress.roles.Zhouzhou.level
	b.queue_free();await get_tree().process_frame
	b=load("res://battle/Battle.tscn").instantiate();add_child(b);b.skip_battle_animations=true
	await get_tree().create_timer(2).timeout
	check(b._find_unit("Zhouzhou").current_level==saved_level and RunProgress.refresh_count()==1 and b._victory_rewards.phase=="done","same-process scene reentry preserves growth and does not re-award")
	b.queue_free();await get_tree().process_frame
	RunProgress.reset_run()
	print("VICTORY_REWARDS failures=",failures)
	get_tree().quit(1 if failures else 0)
