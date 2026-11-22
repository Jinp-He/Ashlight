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
 var hc=h.debug_add_card(card("rocket_11"))
 await get_tree().create_timer(2).timeout
 RunProgress.grant_aspect("rocket_calibrate");RunProgress.grant_aspect("rocket_recycle")
 hc.charge_points=2;b._team.add_buff("charge",3,1);b._team.add_buff("adjustment",1,1)
 b.rules.top={"color":1,"number":3};b.rules.combo=1
 for id in b.rules.enemies:b.rules.enemies[id]=100
 var enemy=b._find_unit("Remy");var hp:float=enemy.get_current_hp()
 var payload=b.v2_payload(hc,enemy)
 h._cards.erase(hc);hc.state=HandCard.STATE_PLAYED
 await b.play_card(payload)
 check(enemy.get_current_hp()==hp-16,"calibration plus shared charge enters Q before both attack hits")
 check(b._team.get_buff_stacks("adjustment")==0 and hc.charge_points==0,"adjustment consumed once and source Q clears")
 check(b._team.get_buff_stacks("charge")==1,"recycle remains for next charged card")
 RunProgress.grant_aspect("irene_link");RunProgress.grant_aspect("irene_whip")
 b._set_summon("summon_snake",1)
 var replacement=h.debug_add_card(card("irene_11"))
 await get_tree().create_timer(2).timeout
 b.rules.top={"color":3,"number":2};b.rules.combo=1
 payload=b.v2_payload(replacement,null);h._cards.erase(replacement);replacement.state=HandCard.STATE_PLAYED
 await b.play_card(payload)
 var linked=[]
 for c in h._cards:
  if c.is_flashback and c.data.id=="irene_16":linked.append(c)
 check(linked.size()==1,"current play replacement creates one flash that survives current expiry")
 h.expire_flashbacks()
 check(not h._cards.any(func(c):return c.is_flashback and c.data.id=="irene_16"),"linked flash expires at next card play")
 var irene=b._find_unit("Irene");irene.mastery=2;b._irene_passive_used=0;b.rules.skill_cooldowns.Irene=3
 RunProgress.grant_aspect("irene_gospel")
 var before:float=b._team.get_shield()
 for i in 3:
  b._team.add_buff("morale",1,1);b._team.remove_buff("morale")
 check(b._irene_passive_used==2 and b.rules.skill_cooldowns.Irene==1 and b._team.get_shield()==before+10,"mastery two allows exactly two effective passive and gospel triggers")
 RunProgress.grant_aspect("rocket_sterilize")
 b.rules.skill_cooldowns.Irene=0;b._team._buff_component.clear_buffs();b._team.reduce_shield(b._team.get_shield())
 b._team.add_buff("poison",5,2);b._team.gain_shield(2)
 var team_hp:float=b._team.get_current_hp();b._tick_poison(b._team)
 check(b._team.get_buff_stacks("poison")==2 and b._team.get_current_hp()==team_hp-2,"poison shield exhaustion halves actual remaining layers before tick")
 RunProgress.grant_aspect("irene_chain");h.deck.draw_pile.assign([card("zhouzhou_14")]);h.deck.discard_pile.assign([card("zhouzhou_16")]);b.rules.top={"color":1,"number":3}
 check(not b.use_irene_skill() and b.rules.skill_cooldowns.Irene==0 and h.deck.discard_pile.size()==1,"filtered skill with no candidates fails without cooldown or shuffle")
 hc.queue_free();replacement.queue_free();b.queue_free();await get_tree().create_timer(2).timeout;RunProgress.reset_run()
 print("ROLE_ASPECT_EDGES failures=",fails);get_tree().quit(1 if fails else 0)
