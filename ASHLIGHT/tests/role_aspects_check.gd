extends Node
var fails:=0
func _ready()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:fails+=1
func card(id:String)->CardData:
 for cd in CardDatabase.new().get_all():
  if cd.id==id:return cd
 return null
func run()->void:
 RunProgress.reset_run()
 var b=load("res://battle/Battle.tscn").instantiate();add_child(b);b.skip_battle_animations=true
 await get_tree().create_timer(2).timeout
 var h=get_tree().get_first_node_in_group("hand_manager")
 for uid in ["Zhouzhou","Irene","Rocket"]:
  var choices=AspectCatalog.sample(3,uid)
  check(choices.size()==3 and choices.all(func(id):return AspectCatalog.ITEMS[id].get("role","Zhouzhou")==uid),"role pool "+uid)
 var d=DeckManager.new();d.draw_pile.assign([card("zhouzhou_14")]);d.discard_pile.assign([card("zhouzhou_11")])
 var result=d.draw_filtered(2,func(cd):return cd.uno_color==1)
 check(result.size()==1 and d.discard_pile.is_empty() and d.draw_pile.size()==1,"filtered shuffle preserves unmatched and returns actual count")
 RunProgress.grant_aspect("rocket_preheat")
 var hc=h.debug_add_card(card("rocket_11"))
 check(hc.charge_points==b._find_unit("Rocket").get_mastery(),"preheat on charged hand entry")
 await get_tree().create_timer(2).timeout
 RunProgress.grant_aspect("rocket_supply");b.rules.top={"color":1,"number":3};b.rules.skill_cooldowns.Rocket=0
 var before:int=hc.charge_points
 for c in h._cards:
  if c!=hc:c.cost_color=1
 hc.cost_color=0
 check(b.use_rocket_skill() and hc.charge_points==before+2 and hc.cost_color==1,"supply adds two only on charged skill target")
 RunProgress.grant_aspect("rocket_calibrate");RunProgress.grant_aspect("rocket_recycle")
 b._team.add_buff("charge",3,1)
 var payload={"cd":card("rocket_11"),"charge":2,"hand_card":hc}
 b._begin_charge_play(payload)
 check(payload.charge==5 and b._team.get_buff_stacks("charge")==0,"shared charge absorbed before effects")
 b._finish_charge_play(payload)
 check(hc.charge_points==0 and b._team.get_buff_stacks("charge")==b._find_unit("Rocket").get_mastery(),"recycle awarded after source charge cleared")
 RunProgress.grant_aspect("rocket_sterilize")
 b._team.add_buff("poison",5,2);b._team.add_buff("loot",1,2);b._team.gain_shield(5);b._team.reduce_shield(b._team.get_shield())
 check(b._team.get_buff_stacks("poison")==3 and b._team.get_buff_stacks("loot")==1,"sterilize rounds each debuff upward and keeps one")
 b._team.reduce_shield(1)
 check(b._team.get_buff_stacks("poison")==3,"zero shield does not retrigger")
 RunProgress.grant_aspect("irene_gospel");b.rules.skill_cooldowns.Irene=3;b._irene_passive_used=0
 b._team.add_buff("morale",1,1)
 var shield:float=b._team.get_shield();b._team.remove_buff("morale")
 check(b.rules.skill_cooldowns.Irene==2 and b._team.get_shield()==shield+5,"gospel follows effective passive")
 b._team.add_buff("morale",1,1);b._team.remove_buff("morale")
 check(b.rules.skill_cooldowns.Irene==2 and b._team.get_shield()==shield+5,"gospel respects passive quota")
 b._irene_passive_used=0;b.rules.skill_cooldowns.Irene=0
 b._team.add_buff("morale",1,1);b._team.remove_buff("morale")
 check(b._irene_passive_used==0 and b._team.get_shield()==shield+5,"ready skill grants no gospel shield")
 RunProgress.grant_aspect("irene_chain");h.deck.draw_pile.assign([card("zhouzhou_14")]);h.deck.discard_pile.assign([card("zhouzhou_11")]);b.rules.top={"color":1,"number":3}
 var old:int=h._cards.size()
 check(b.use_irene_skill() and h._cards.size()==old+1 and not h._cards[-1].is_flashback and h.deck.discard_pile.is_empty(),"chain draws real matching card from discard after shuffle")
 RunProgress.grant_aspect("irene_rain")
 var e=b._find_unit("Remy");var targets:Array[UnitRoot]=[e]
 b._apply_stat("poison",2,1,targets,b._find_unit("Irene"))
 check(e.get_buff_stacks("poison")==4,"rain adds two on enemy debuff")
 var effect={"caster":b._find_unit("Irene"),"targets":targets,"stat":"double_debuffs","value":0,"hits":1}
 b._v2_apply_resolved(effect)
 check(e.get_buff_stacks("poison")==10,"doubling then rain once")
 RunProgress.grant_aspect("irene_whip");RunProgress.grant_aspect("irene_link")
 b._set_summon("summon_fox",1)
 await b._act_summon()
 check(b.summon.remaining==1,"whip spends two existing actions")
 old=h._cards.size()
 await b._act_summon()
 check(b.summon.is_empty() and h._cards.size()==old+1 and h._cards[-1].is_flashback and h._cards[-1].data.id=="irene_11","exhaust grants corresponding flash once without overspend")
 b._set_summon("summon_snake",1);old=h._cards.size();b._set_summon("summon_snake",2)
 check(h._cards.size()==old+1 and b.summon.remaining==3 and b.summon.damage==2,"same summon replacement grants flash and refreshes values")
 h.expire_flashbacks();old=h._cards.size();b._set_summon("summon_deer",1)
 check(h._cards.size()==old+1 and h._cards[-1].is_flashback,"new flash created after current expiry remains in hand")
 b.queue_free();await get_tree().create_timer(2).timeout;RunProgress.reset_run()
 print("ROLE_ASPECTS failures=",fails);get_tree().quit(1 if fails else 0)
