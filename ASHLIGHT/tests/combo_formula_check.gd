extends Node
var fails:=0
func _ready()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("PASS " if ok else "FAIL ",msg)
 if not ok:fails+=1
func card(id:String)->CardData:
 for c in CardDatabase.new().get_all():
  if c.id==id:return c
 return null
func run()->void:
 RunProgress.reset_run()
 var stages=[1,2,3,4,5,6,8,10]
 var damage=[2,2,3,4,5,7,10,14];var slow=[2,2,2,2,2,3,4,5];var cautious=[3,3,3,3,3,3,4,5]
 for i in stages.size():
  var c:int=stages[i]
  check(ComboGrowth.scale_value(2,c)==damage[i] and 2+ComboGrowth.increase(c,2)==slow[i] and 3+ComboGrowth.increase(c,3)==cautious[i],"table parity at combo "+str(c))
 check(ComboGrowth.numerator(20)>ComboGrowth.numerator(10),"combo remains uncapped")
 check(card("irene_11").effects[0].summon_damage(0,6)==3 and card("irene_15").effects[0].summon_damage(0,6)==5 and card("irene_16").effects[0].summon_damage(0,6)==3,"summon division and upward rounding")
 for uid in ["Zhouzhou","Irene","Rocket"]:
  for cd in CardDatabase.new().get_by_role(uid):
   if cd.id.get_slice("_",1).to_int()<11:continue
   for c in stages:check(not cd.effect_text(cd.base_number,0,c).is_empty(),cd.id+" preview "+str(c))
 var b=load("res://battle/Battle.tscn").instantiate();add_child(b);b.skip_battle_animations=true
 await get_tree().create_timer(2).timeout
 var h=get_tree().get_first_node_in_group("hand_manager");var e=b._find_unit("Remy");e.set_max_hp(10000)
 for c in [1,4,6,10]:
  var cd=card("zhouzhou_11");var payload={"cd":cd,"uid":"Zhouzhou","selected":"Remy","color":cd.uno_color,"base":cd.base_number,"charge":0}
  var before:float=e.get_current_hp();await b._v2_play_effect(payload,cd.base_number,c)
  check(e.get_current_hp()==before-2*ComboGrowth.scale_value(2,c),"Bengquan two hits actual "+str(c))
 var cd=card("zhouzhou_13");h.deck.draw_pile.assign([card("zhouzhou_11")]);var before:int=h._cards.size()
 await b._v2_play_effect({"cd":cd,"uid":"Zhouzhou","selected":"","base":2,"charge":0},2,6)
 check(h._cards.size()==before+3,"Tage division two actual")
 cd=card("zhouzhou_17");h.deck.draw_pile.assign([card("zhouzhou_11"),card("zhouzhou_11"),card("zhouzhou_11"),card("zhouzhou_11"),card("zhouzhou_11")]);before=h._cards.size()
 await b._v2_play_effect({"cd":cd,"uid":"Zhouzhou","selected":"","base":5,"charge":0},5,8)
 check(h._cards.size()==before+4,"Guanqi division three actual")
 var targets:Array[Dictionary]=[{"uid":"Zhouzhou","value":7,"combo":4,"morale_on_success":true}]
 var hp:float=e.get_current_hp();await b._counter_attack(e,targets)
 check(e.get_current_hp()==hp-15,"delayed counter uses new multiplier")
 cd=card("rocket_12");var shield:float=b._team.get_shield()
 await b._v2_play_effect({"cd":cd,"uid":"Rocket","selected":"","base":3,"charge":4},3,2)
 check(b._team.get_shield()==shield+12,"base and conditional shields individually rounded consistently with preview")
 b.queue_free();await get_tree().create_timer(2).timeout;RunProgress.reset_run()
 print("COMBO_FORMULA failures=",fails);get_tree().quit(1 if fails else 0)
